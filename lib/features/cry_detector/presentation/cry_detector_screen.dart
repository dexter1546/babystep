import 'dart:async';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../quick_log/domain/log_provider.dart';
import '../../baby/domain/baby_provider.dart';
import '../domain/cry_detector_service.dart';
import 'feeding_predictor_card.dart';
import 'pattern_alerts_card.dart';
import 'growth_percentile_card.dart';

class CryDetectorScreen extends ConsumerWidget {
  const CryDetectorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(todayLogsProvider).valueOrNull ?? [];
    final baby = ref.watch(activeBabyProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 48),
      child: Column(
        children: [
          _CryCard(logs: logs),
          const SizedBox(height: 16),
          _SleepPredictorCard(logs: logs, babyBirthDate: baby?.birthDate),
          const SizedBox(height: 16),
          FeedingPredictorCard(logs: logs, babyBirthDate: baby?.birthDate),
          const SizedBox(height: 16),
          PatternAlertsCard(logs: logs, babyBirthDate: baby?.birthDate),
          const SizedBox(height: 16),
          const GrowthPercentileCard(),
        ],
      ),
    );
  }
}

// ── States ────────────────────────────────────────────────────────────────────

enum _CardState { idle, loading, listening, result, noResult, error }

// ── Card ──────────────────────────────────────────────────────────────────────

class _CryCard extends StatefulWidget {
  final List<Map<String, dynamic>> logs;
  const _CryCard({required this.logs});

  @override
  State<_CryCard> createState() => _CryCardState();
}

class _CryCardState extends State<_CryCard> {
  final _service = CryDetectorService();
  _CardState _state = _CardState.idle;
  CryType? _result;
  double _confidence = 0;
  StreamSubscription<CryDetectionResult>? _sub;
  Timer? _timeout;

  // ── Last feeding time from logs ────────────────────────────────────────────

  String? get _lastFeedingAgo {
    final feedings = widget.logs.where((l) => l['type'] == 'feeding').toList();
    if (feedings.isEmpty) return null;
    feedings.sort((a, b) {
      final ta = a['timestamp'] is Timestamp
          ? (a['timestamp'] as Timestamp).toDate()
          : DateTime(0);
      final tb = b['timestamp'] is Timestamp
          ? (b['timestamp'] as Timestamp).toDate()
          : DateTime(0);
      return tb.compareTo(ta);
    });
    final ts = feedings.first['timestamp'];
    if (ts == null) return null;
    final dt = ts is Timestamp ? ts.toDate() : DateTime.now();
    final diff = DateTime.now().difference(dt);
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    return h > 0 ? '${h}h ${m}p' : '${m}p';
  }

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  Future<void> _start() async {
    setState(() => _state = _CardState.loading);

    final perm = await Permission.microphone.request();
    if (perm != PermissionStatus.granted) {
      if (mounted) setState(() => _state = _CardState.idle);
      return;
    }

    try {
      await _service.init();
      await _service.start();
    } catch (_) {
      if (mounted) setState(() => _state = _CardState.error);
      return;
    }

    if (!mounted) return;
    setState(() => _state = _CardState.listening);

    _sub = _service.results.listen((r) {
      if (r.cryType != null && mounted) _showResult(r.cryType!, r.confidence);
    });

    _timeout = Timer(const Duration(seconds: 25), () {
      if (_state == _CardState.listening && mounted) {
        _sub?.cancel();
        _service.stop();
        setState(() => _state = _CardState.noResult);
      }
    });
  }

  void _showResult(CryType type, double conf) {
    _timeout?.cancel();
    _sub?.cancel();
    _service.stop();
    setState(() {
      _state = _CardState.result;
      _result = type;
      _confidence = conf;
    });
  }

  void _reset() {
    _timeout?.cancel();
    _sub?.cancel();
    _service.stop();
    if (mounted) setState(() => _state = _CardState.idle);
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _sub?.cancel();
    _service.dispose();
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border(left: BorderSide(color: AppColors.lavender, width: 3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.lavender.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const FaIcon(FontAwesomeIcons.wandMagicSparkles,
                  size: 16, color: AppColors.lavender),
              const SizedBox(width: 8),
              Text('Cry Detector AI', style: AppTextStyles.titleMedium),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.lavender.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: AppColors.lavender.withValues(alpha: 0.3)),
                ),
                child: Text('BETA',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: AppColors.lavender)),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Body
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: switch (_state) {
              _CardState.idle      => _IdleBody(onStart: _start),
              _CardState.loading   => const _LoadingBody(),
              _CardState.listening => const _ListeningBody(),
              _CardState.result    => _ResultBody(
                  type: _result!,
                  confidence: _confidence,
                  lastFeedingAgo: _lastFeedingAgo,
                  onReset: _reset,
                ),
              _CardState.noResult  => _NoResultBody(onRetry: _reset),
              _CardState.error     => _ErrorBody(onRetry: _reset),
            },
          ),
        ],
      ),
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _IdleBody extends StatelessWidget {
  final VoidCallback onStart;
  const _IdleBody({required this.onStart});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onStart,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [AppColors.lavender, AppColors.rose]),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          'Start monitoring',
          style: AppTextStyles.titleMedium.copyWith(color: Colors.white),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
                strokeWidth: 2.5, color: AppColors.lavender),
          ),
        ),
      );
}

class _ListeningBody extends StatelessWidget {
  const _ListeningBody();

  @override
  Widget build(BuildContext context) => Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: AppColors.lavender),
          ),
          const SizedBox(width: 12),
          Text('Listening…',
              style: AppTextStyles.bodyMedium.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      );
}

class _ResultBody extends StatelessWidget {
  final CryType type;
  final double confidence;
  final String? lastFeedingAgo;
  final VoidCallback onReset;

  const _ResultBody({
    required this.type,
    required this.confidence,
    required this.lastFeedingAgo,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${type.emoji} ${type.label} — ${(confidence * 100).toStringAsFixed(0)}%',
                style: AppTextStyles.titleMedium,
              ),
              if (lastFeedingAgo != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Last feeding: $lastFeedingAgo ago',
                  style: AppTextStyles.bodySmall.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: onReset,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.lavender.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: AppColors.lavender.withValues(alpha: 0.3)),
            ),
            child: Text('Retry',
                style: AppTextStyles.labelMedium
                    .copyWith(color: AppColors.lavender)),
          ),
        ),
      ],
    );
  }
}

// ── No result / Error bodies ──────────────────────────────────────────────────

class _NoResultBody extends StatelessWidget {
  final VoidCallback onRetry;
  const _NoResultBody({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const FaIcon(FontAwesomeIcons.earDeaf, size: 16,
            color: AppColors.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(
          child: Text('No crying detected in 25 seconds.',
              style: AppTextStyles.bodySmall.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onRetry,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.lavender.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.lavender.withValues(alpha: 0.3)),
            ),
            child: Text('Retry',
                style: AppTextStyles.labelMedium.copyWith(color: AppColors.lavender)),
          ),
        ),
      ],
    );
  }
}

class _ErrorBody extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorBody({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const FaIcon(FontAwesomeIcons.triangleExclamation, size: 16,
            color: AppColors.warning),
        const SizedBox(width: 10),
        Expanded(
          child: Text('Model not found. Place yamnet.tflite in assets/models/.',
              style: AppTextStyles.bodySmall.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
      ],
    );
  }
}

// ── Sleep predictor card ───────────────────────────────────────────────────────

class _SleepPredictorCard extends StatefulWidget {
  final List<Map<String, dynamic>> logs;
  final DateTime? babyBirthDate;

  const _SleepPredictorCard({required this.logs, required this.babyBirthDate});

  @override
  State<_SleepPredictorCard> createState() => _SleepPredictorCardState();
}

class _SleepPredictorCardState extends State<_SleepPredictorCard> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  // Age-appropriate awake window in minutes
  int get _awakeWindowMinutes {
    if (widget.babyBirthDate == null) return 120;
    final months = DateTime.now().difference(widget.babyBirthDate!).inDays ~/ 30;
    if (months < 3)  return 90;
    if (months < 6)  return 120;
    if (months < 12) return 180;
    if (months < 24) return 240;
    return 360;
  }

  // Sorted sleep logs (newest first)
  List<Map<String, dynamic>> get _sleepLogs {
    final s = widget.logs.where((l) => l['type'] == 'sleep').toList();
    s.sort((a, b) {
      final ta = a['timestamp'] is Timestamp ? (a['timestamp'] as Timestamp).toDate() : DateTime(0);
      final tb = b['timestamp'] is Timestamp ? (b['timestamp'] as Timestamp).toDate() : DateTime(0);
      return tb.compareTo(ta);
    });
    return s;
  }

  /// Find how long the last sleep was (fellAsleep→wokeUp pair).
  /// Returns null if no pair found.
  int? _lastSleepDurationMinutes(List<Map<String, dynamic>> sleepLogs) {
    // sleepLogs is newest-first. Find latest wokeUp then the fellAsleep before it.
    DateTime? wokeUpTime;
    for (final log in sleepLogs) {
      final et = log['eventType'] as String?;
      final t = _toDate(log['timestamp']);
      if (t == null) continue;
      if (wokeUpTime == null) {
        if (et == 'wokeUp') {
          wokeUpTime = t;
        }
        continue;
      }
      if (et == 'fellAsleep') {
        return wokeUpTime.difference(t).inMinutes;
      }
    }
    return null;
  }

  /// Shorten the awake window if the baby didn't sleep enough.
  int _adjustedWindow(int baseWindow, int? sleepMin) {
    if (sleepMin == null) return baseWindow;
    if (sleepMin < 20)  return (baseWindow * 0.50).round(); // micro nap
    if (sleepMin < 40)  return (baseWindow * 0.65).round(); // short nap
    if (sleepMin < 60)  return (baseWindow * 0.80).round(); // decent nap
    return baseWindow; // 60+ min → fully rested
  }

  DateTime? _toDate(dynamic ts) =>
      ts is Timestamp ? ts.toDate() : null;

  String _hm(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _duration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '${m}m';
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final sleep = _sleepLogs;
    final latest = sleep.isNotEmpty ? sleep.first : null;
    final latestType = latest?['eventType'] as String?;
    final latestTime = _toDate(latest?['timestamp']);

    // Currently sleeping
    if (latestType == 'fellAsleep' && latestTime != null) {
      final elapsed = DateTime.now().difference(latestTime).inMinutes;
      return _card(context, child: Row(
        children: [
          const Text('💤', style: TextStyle(fontSize: 28)),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Currently sleeping', style: AppTextStyles.titleMedium),
              Text('Sleeping for: ${_duration(elapsed)}',
                  style: AppTextStyles.bodySmall.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
        ],
      ));
    }

    // No wake data
    if (latestType != 'wokeUp' || latestTime == null) {
      return _card(context, child: Row(
        children: [
          const Text('🌙', style: TextStyle(fontSize: 28)),
          const SizedBox(width: 14),
          Expanded(
            child: Text('Log a sleep event to get a prediction',
                style: AppTextStyles.bodySmall.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        ],
      ));
    }

    // How long did the baby actually sleep?
    final sleepDurationMin = _lastSleepDurationMinutes(sleep);

    // Adjust awake window based on sleep quality
    final baseWindow = _awakeWindowMinutes;
    final window = _adjustedWindow(baseWindow, sleepDurationMin);

    // Prediction
    final awakeMinutes = DateTime.now().difference(latestTime).inMinutes;
    final sleepiness = (awakeMinutes / window).clamp(0.0, 1.0);
    final predicted = latestTime.add(Duration(minutes: window));
    final remaining = predicted.difference(DateTime.now()).inMinutes;

    final color = sleepiness > 0.85
        ? AppColors.rose
        : sleepiness > 0.6
            ? AppColors.honey
            : AppColors.mint;

    final statusLabel = sleepiness > 0.85
        ? 'Very tired'
        : sleepiness > 0.6
            ? 'Getting sleepy'
            : 'Still active';

    return _card(context, child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Status row
        Row(
          children: [
            Text(sleepiness > 0.85 ? '😪' : sleepiness > 0.6 ? '😴' : '😊',
                style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(statusLabel, style: AppTextStyles.titleMedium.copyWith(color: color)),
                  Text(
                    'Awake for: ${_duration(awakeMinutes)} / ~${_duration(window)}'
                    '${sleepDurationMin != null && sleepDurationMin < 60 ? '  (short nap: ${_duration(sleepDurationMin)})' : sleepDurationMin != null ? '  (slept ${_duration(sleepDurationMin)})' : ''}',
                    style: AppTextStyles.bodySmall.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Sleepiness bar (green → yellow → red gradient)
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: sleepiness),
          duration: const Duration(milliseconds: 600),
          builder: (_, v, _) => ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              children: [
                Container(
                  height: 8,
                  width: double.infinity,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                FractionallySizedBox(
                  widthFactor: v,
                  child: Container(
                    height: 8,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.mint, AppColors.honey, AppColors.rose],
                        stops: [0.0, 0.6, 1.0],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Predicted time
        Row(
          children: [
            FaIcon(FontAwesomeIcons.moon, size: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              remaining > 0
                  ? 'Expected sleep: ~${_hm(predicted)} (in ${_duration(remaining)})'
                  : 'Time to sleep! (~${_hm(predicted)})',
              style: AppTextStyles.bodySmall.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ],
    ));
  }

  Widget _card(BuildContext context, {required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.honey,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.honey.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Container(
      margin: const EdgeInsets.only(left: 3),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FaIcon(FontAwesomeIcons.moon, size: 16, color: AppColors.honey),
              const SizedBox(width: 8),
              Text('Sleep Predictor', style: AppTextStyles.titleMedium),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.honey.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.honey.withValues(alpha: 0.3)),
                ),
                child: Text('AI',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: AppColors.honey)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
      ),
    );
  }
}
