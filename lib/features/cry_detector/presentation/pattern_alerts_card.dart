import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class PatternAlertsCard extends StatefulWidget {
  const PatternAlertsCard({
    super.key,
    required this.logs,
    this.babyBirthDate,
  });

  final List<Map<String, dynamic>> logs;
  final DateTime? babyBirthDate;

  @override
  State<PatternAlertsCard> createState() => _PatternAlertsCardState();
}

class _PatternAlertsCardState extends State<PatternAlertsCard> {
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

  List<Map<String, dynamic>> get logs => widget.logs;
  DateTime? get babyBirthDate => widget.babyBirthDate;

  // ---------------------------------------------------------------------------
  // Age helpers
  // ---------------------------------------------------------------------------

  String _fmtMin(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h > 0 && m > 0) return '$h hour $m min';
    if (h > 0) return '$h hour${h > 1 ? 's' : ''}';
    return '$m min';
  }

  int get _babyAgeMonths {
    if (babyBirthDate == null) return 6;
    final now = DateTime.now();
    return (now.year - babyBirthDate!.year) * 12 +
        now.month -
        babyBirthDate!.month;
  }

  // ---------------------------------------------------------------------------
  // Age-based defaults (used as "average" since we only have today's data)
  // ---------------------------------------------------------------------------

  double get _avgFeedings {
    if (_babyAgeMonths < 6) return 8;
    if (_babyAgeMonths < 12) return 6;
    return 5;
  }

  double get _avgSleepMinutes {
    if (_babyAgeMonths < 6) return 840; // 14 h
    if (_babyAgeMonths < 12) return 720; // 12 h
    return 660; // 11 h
  }

  /// Max gap between feedings (minutes) appropriate for the baby's age.
  double get _feedingIntervalMinutes {
    if (_babyAgeMonths < 3) return 180; // 3 h
    if (_babyAgeMonths < 6) return 240; // 4 h
    if (_babyAgeMonths < 12) return 300; // 5 h
    return 360; // 6 h
  }

  // ---------------------------------------------------------------------------
  // Today's log analysis
  // ---------------------------------------------------------------------------

  List<Map<String, dynamic>> get _todayLogs {
    final now = DateTime.now();
    return logs.where((log) {
      final ts = _timestamp(log);
      return ts != null &&
          ts.year == now.year &&
          ts.month == now.month &&
          ts.day == now.day;
    }).toList();
  }

  DateTime? _timestamp(Map<String, dynamic> log) {
    final raw = log['timestamp'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return null;
  }

  int get _todayFeedingCount => _todayLogs
      .where((l) =>
          l['type'] == 'feeding' ||
          l['type'] == 'breastfeeding' ||
          l['type'] == 'bottle')
      .length;

  double get _todaySleepMinutes {
    final sleepLogs = _todayLogs.where((l) => l['type'] == 'sleep').toList();
    // Sort oldest first
    sleepLogs.sort((a, b) {
      final ta = a['timestamp'] is Timestamp ? (a['timestamp'] as Timestamp).toDate() : DateTime(0);
      final tb = b['timestamp'] is Timestamp ? (b['timestamp'] as Timestamp).toDate() : DateTime(0);
      return ta.compareTo(tb);
    });
    double total = 0;
    DateTime? asleepAt;
    for (final log in sleepLogs) {
      final ts = log['timestamp'];
      final time = ts is Timestamp ? ts.toDate() : DateTime.now();
      if (log['eventType'] == 'fellAsleep') {
        asleepAt = time;
      } else if (log['eventType'] == 'wokeUp' && asleepAt != null) {
        total += time.difference(asleepAt).inMinutes;
        asleepAt = null;
      }
    }
    // If still sleeping, count until now
    if (asleepAt != null) {
      total += DateTime.now().difference(asleepAt).inMinutes;
    }
    return total;
  }

  DateTime? get _lastDiaperTime {
    DateTime? latest;
    for (final log in _todayLogs) {
      if (log['type'] == 'diaper') {
        final ts = _timestamp(log);
        if (ts != null && (latest == null || ts.isAfter(latest))) {
          latest = ts;
        }
      }
    }
    return latest;
  }

  DateTime? get _lastFeedingTime {
    DateTime? latest;
    for (final log in _todayLogs) {
      if (log['type'] == 'feeding' ||
          log['type'] == 'breastfeeding' ||
          log['type'] == 'bottle') {
        final ts = _timestamp(log);
        if (ts != null && (latest == null || ts.isAfter(latest))) {
          latest = ts;
        }
      }
    }
    return latest;
  }

  // ---------------------------------------------------------------------------
  // Alert generation
  // ---------------------------------------------------------------------------

  List<_Alert> get _alerts {
    final alerts = <_Alert>[];
    final now = DateTime.now();

    // 1. Less feeding than usual
    if (_todayFeedingCount < _avgFeedings * 0.7) {
      alerts.add(_Alert(
        emoji: '\u{1F37C}', // baby bottle
        title: 'Less feeding than usual',
        description:
            'Only $_todayFeedingCount feedings today vs ~${_avgFeedings.round()} average.',
        color: AppColors.rose,
      ));
    }

    // 2. More feeding than usual
    if (_todayFeedingCount > _avgFeedings * 1.4) {
      alerts.add(_Alert(
        emoji: '\u{1F37C}',
        title: 'More feeding than usual',
        description:
            '$_todayFeedingCount feedings today vs ~${_avgFeedings.round()} average.',
        color: AppColors.honey,
      ));
    }

    // 3. Less sleep than usual
    if (_todaySleepMinutes < _avgSleepMinutes * 0.7) {
      final todayStr = _fmtMin(_todaySleepMinutes.round());
      final avgStr = _fmtMin(_avgSleepMinutes.round());
      alerts.add(_Alert(
        emoji: '\u{1F634}', // sleeping face
        title: 'Less sleep than usual',
        description: 'Only $todayStr of sleep today vs ~$avgStr average.',
        color: AppColors.rose,
      ));
    }

    // 4. No diaper change for X hours
    if (_lastDiaperTime != null) {
      final diaperMinsSince = now.difference(_lastDiaperTime!).inMinutes;
      if (diaperMinsSince > 240) {
        final diaperStr = _fmtMin(diaperMinsSince);
        alerts.add(_Alert(
          emoji: '\u{1F9F7}', // safety pin
          title: 'No diaper change for $diaperStr',
          description:
              'Last diaper change was $diaperStr ago.',
          color: AppColors.rose,
        ));
      }
    }

    // 5. No feeding for X hours (age-appropriate interval + 30 min)
    if (_lastFeedingTime != null) {
      final feedMinsSince = now.difference(_lastFeedingTime!).inMinutes;
      final threshold = _feedingIntervalMinutes + 30;
      if (feedMinsSince > threshold) {
        final feedStr = _fmtMin(feedMinsSince);
        alerts.add(_Alert(
          emoji: '\u{23F0}', // alarm clock
          title: 'No feeding for $feedStr',
          description:
              'Last feeding was $feedStr ago. Consider offering a feed.',
          color: AppColors.rose,
        ));
      }
    }

    return alerts;
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final alertList = _alerts;
    return _card(
      context,
      alertList: alertList,
      child: alertList.isEmpty ? _noAlerts() : _alertsList(alertList),
    );
  }

  Widget _noAlerts() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'All looks good! \u{1F60A}',
        textAlign: TextAlign.center,
        style: AppTextStyles.titleMedium.copyWith(color: AppColors.mint),
      ),
    );
  }

  Widget _alertsList(List<_Alert> alerts) {
    return Column(
      children: [
        for (int i = 0; i < alerts.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _alertItem(alerts[i]),
        ],
      ],
    );
  }

  Widget _alertItem(_Alert alert) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: alert.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(alert.emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.title,
                  style:
                      AppTextStyles.labelLarge.copyWith(color: alert.color),
                ),
                const SizedBox(height: 2),
                Text(
                  alert.description,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: alert.color.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required List<_Alert> alertList,
    required Widget child,
  }) {
    final accentColor = alertList.isEmpty ? AppColors.mint : AppColors.rose;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: accentColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.08),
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
                FaIcon(
                  FontAwesomeIcons.triangleExclamation,
                  size: 16,
                  color: accentColor,
                ),
                const SizedBox(width: 8),
                Text('Pattern Alerts', style: AppTextStyles.titleMedium),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'AI',
                    style: AppTextStyles.labelSmall
                        .copyWith(color: accentColor),
                  ),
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

// ---------------------------------------------------------------------------
// Internal alert model
// ---------------------------------------------------------------------------

class _Alert {
  const _Alert({
    required this.emoji,
    required this.title,
    required this.description,
    required this.color,
  });

  final String emoji;
  final String title;
  final String description;
  final Color color;
}
