import 'package:equatable/equatable.dart';

enum SleepEventType { fellAsleep, wokeUp }

class SleepLog extends Equatable {
  final String id;
  final DateTime timestamp;
  final SleepEventType eventType;

  /// Ha wakeUp, akkor mennyi ideig aludt (ms) — a megelőző fellAsleep alapján számítva
  final Duration? sleepDuration;

  const SleepLog({
    required this.id,
    required this.timestamp,
    required this.eventType,
    this.sleepDuration,
  });

  bool get isFellAsleep => eventType == SleepEventType.fellAsleep;

  String get summary => switch (eventType) {
        SleepEventType.fellAsleep => 'Fell asleep',
        SleepEventType.wokeUp =>
          sleepDuration != null ? 'Woke up · ${_formatDuration(sleepDuration!)}' : 'Woke up',
      };

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '$h h';
    return '$m min';
  }

  @override
  List<Object?> get props => [id, timestamp, eventType, sleepDuration];
}
