import 'dart:async';
import 'dart:typed_data';
import 'package:record/record.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

// ── Constants ─────────────────────────────────────────────────────────────────

const _kSampleRate = 16000;
const _kChunkSamples = 15600; // ~0.975 s at 16 kHz
const _kChunkBytes = _kChunkSamples * 2;
const _kBabyCryClass = 22; // "Baby cry, infant cry"
const _kCryingClass = 21;  // "Crying, sobbing"
const _kConfidenceThreshold = 0.25;

/// Sliding window: last ~40 chunks ≈ 39 seconds of data
const _kWindowSize = 40;
/// Minimum crying chunks before type classification kicks in
const _kMinCryingChunks = 8;

// ── Cry type ──────────────────────────────────────────────────────────────────

enum CryType {
  hungry,    // 🍼
  tired,     // 😴
  pain,      // 😣
  gas,       // 💨
  lonely,    // 🤗
}

extension CryTypeInfo on CryType {
  String get emoji {
    switch (this) {
      case CryType.hungry: return '🍼';
      case CryType.tired:  return '😴';
      case CryType.pain:   return '😣';
      case CryType.gas:    return '💨';
      case CryType.lonely: return '🤗';
    }
  }

  String get label {
    switch (this) {
      case CryType.hungry: return 'Hunger';
      case CryType.tired:  return 'Tired';
      case CryType.pain:   return 'Pain';
      case CryType.gas:    return 'Gas / Colic';
      case CryType.lonely: return 'Needs attention';
    }
  }

  String get description {
    switch (this) {
      case CryType.hungry:
        return 'Rhythmic, repetitive cry — baby is likely hungry.';
      case CryType.tired:
        return 'Soft, whiny cry — baby may be tired.';
      case CryType.pain:
        return 'Sharp, intense, continuous cry — may indicate pain.';
      case CryType.gas:
        return 'Short, tense bursts — gas or swallowed air.';
      case CryType.lonely:
        return 'Intermittent, moderate cry — baby needs attention.';
    }
  }
}

// ── Result model ──────────────────────────────────────────────────────────────

class CryDetectionResult {
  final bool isCrying;
  final double confidence;
  final DateTime timestamp;
  /// Null until enough data is collected for classification
  final CryType? cryType;

  const CryDetectionResult({
    required this.isCrying,
    required this.confidence,
    required this.timestamp,
    this.cryType,
  });
}

// ── Heuristic classifier ──────────────────────────────────────────────────────

CryType _classify(List<_WindowEntry> window) {
  final crying = window.where((e) => e.isCrying).toList();
  if (crying.isEmpty) return CryType.lonely;

  final n = crying.length;
  final avgConf = crying.fold(0.0, (s, e) => s + e.confidence) / n;
  final maxConf = crying.fold(0.0, (s, e) => e.confidence > s ? e.confidence : s);

  // Count burst transitions (silence → cry)
  int bursts = 0;
  bool lastCrying = false;
  for (final e in window) {
    if (e.isCrying && !lastCrying) bursts++;
    lastCrying = e.isCrying;
  }

  // Cry ratio (fraction of window that is crying)
  final cryRatio = crying.length / window.length;

  // Confidence trend: is second half louder than first half?
  final firstHalf  = crying.take(n ~/ 2).toList();
  final secondHalf = crying.skip(n ~/ 2).toList();
  final firstAvg  = firstHalf.isEmpty  ? 0.0 : firstHalf.fold(0.0,  (s, e) => s + e.confidence) / firstHalf.length;
  final secondAvg = secondHalf.isEmpty ? 0.0 : secondHalf.fold(0.0, (s, e) => s + e.confidence) / secondHalf.length;
  final increasing = secondAvg > firstAvg + 0.05;

  // ── Rules (order matters) ────────────────────────────────────────────────
  // Pain: very high intensity, nearly continuous
  if (maxConf > 0.65 && cryRatio > 0.75) return CryType.pain;

  // Hungry: rhythmic bursts (≥3), medium-high confidence, escalating
  if (bursts >= 3 && cryRatio > 0.35 && cryRatio < 0.80 && increasing) {
    return CryType.hungry;
  }

  // Gas: many short bursts with long pauses
  if (bursts >= 4 && cryRatio < 0.45) return CryType.gas;

  // Tired: low intensity, fairly continuous, trailing off
  if (avgConf < 0.42 && cryRatio > 0.45) return CryType.tired;

  // Default
  return CryType.lonely;
}

// ── Internal window entry ─────────────────────────────────────────────────────

class _WindowEntry {
  final bool isCrying;
  final double confidence;
  const _WindowEntry(this.isCrying, this.confidence);
}

// ── Service ───────────────────────────────────────────────────────────────────

class CryDetectorService {
  Interpreter? _interpreter;
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _audioSub;
  final _buffer = <int>[];
  final _window = <_WindowEntry>[];

  final _resultController =
      StreamController<CryDetectionResult>.broadcast();

  Stream<CryDetectionResult> get results => _resultController.stream;

  bool _running = false;
  bool get isRunning => _running;

  // ── Init ────────────────────────────────────────────────────────────────────

  Future<void> init() async {
    _interpreter =
        await Interpreter.fromAsset('assets/models/yamnet.tflite');
  }

  bool get isReady => _interpreter != null;

  // ── Start / Stop ────────────────────────────────────────────────────────────

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _buffer.clear();
    _window.clear();

    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _kSampleRate,
        numChannels: 1,
      ),
    );

    _audioSub = stream.listen(_onAudioData);
  }

  Future<void> stop() async {
    _running = false;
    await _audioSub?.cancel();
    _audioSub = null;
    await _recorder.stop();
    _buffer.clear();
    _window.clear();
  }

  void dispose() {
    stop();
    _resultController.close();
    _interpreter?.close();
  }

  // ── Audio pipeline ──────────────────────────────────────────────────────────

  void _onAudioData(Uint8List data) {
    _buffer.addAll(data);

    while (_buffer.length >= _kChunkBytes) {
      final chunk = Uint8List.fromList(_buffer.sublist(0, _kChunkBytes));
      _buffer.removeRange(0, _kChunkBytes);
      _infer(chunk);
    }
  }

  void _infer(Uint8List pcm16) {
    if (_interpreter == null) return;

    // Convert PCM16 little-endian → float32 normalised to [-1, 1]
    final samples = Float32List(_kChunkSamples);
    for (int i = 0; i < _kChunkSamples; i++) {
      final lo = pcm16[i * 2] & 0xFF;
      final hi = pcm16[i * 2 + 1] & 0xFF;
      int s16 = (hi << 8) | lo;
      if (s16 >= 0x8000) s16 -= 0x10000;
      samples[i] = s16 / 32768.0;
    }

    // YAMNet: input [15600], output [1, 521]
    final output = [List<double>.filled(521, 0.0)];
    _interpreter!.run(samples, output);

    final scores  = output[0];
    final babyCry = scores[_kBabyCryClass];
    final crying  = scores[_kCryingClass];
    final score   = babyCry > crying ? babyCry : crying;
    final isCrying = score >= _kConfidenceThreshold;

    // Update sliding window
    _window.add(_WindowEntry(isCrying, score));
    if (_window.length > _kWindowSize) _window.removeAt(0);

    // Classify only when enough crying data is present
    final cryingCount = _window.where((e) => e.isCrying).length;
    final cryType = (isCrying && cryingCount >= _kMinCryingChunks)
        ? _classify(_window)
        : null;

    _resultController.add(CryDetectionResult(
      isCrying: isCrying,
      confidence: score,
      timestamp: DateTime.now(),
      cryType: cryType,
    ));
  }
}
