import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class FeedingPredictorCard extends StatefulWidget {
  final List<Map<String, dynamic>> logs;
  final DateTime? babyBirthDate;

  const FeedingPredictorCard({
    super.key,
    required this.logs,
    this.babyBirthDate,
  });

  @override
  State<FeedingPredictorCard> createState() => _FeedingPredictorCardState();
}

class _FeedingPredictorCardState extends State<FeedingPredictorCard> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  int _ageBasedDefaultMinutes() {
    if (widget.babyBirthDate == null) return 180;
    final ageMonths = DateTime.now().difference(widget.babyBirthDate!).inDays / 30.44;
    if (ageMonths < 3) return 150;
    if (ageMonths < 6) return 180;
    if (ageMonths < 12) return 240;
    return 300;
  }

  List<DateTime> _recentFeedingTimes() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    final feedingTimes = <DateTime>[];

    for (final log in widget.logs) {
      if (log['type'] != 'feeding') continue;

      DateTime? ts;
      final raw = log['timestamp'];
      if (raw is Timestamp) {
        ts = raw.toDate();
      } else if (raw is DateTime) {
        ts = raw;
      } else if (raw is String) {
        ts = DateTime.tryParse(raw);
      }

      if (ts != null && ts.isAfter(todayStart)) {
        feedingTimes.add(ts);
      }
    }

    feedingTimes.sort((a, b) => a.compareTo(b));
    return feedingTimes;
  }

  /// Returns average interval in minutes from the last 5 feedings, or null if
  /// fewer than 2 data points.
  double? _averageIntervalMinutes(List<DateTime> times) {
    if (times.length < 2) return null;

    final recent = times.length > 5 ? times.sublist(times.length - 5) : times;
    double totalMinutes = 0;
    for (int i = 1; i < recent.length; i++) {
      totalMinutes += recent[i].difference(recent[i - 1]).inMinutes;
    }
    return totalMinutes / (recent.length - 1);
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDuration(Duration d) {
    final totalMin = d.inMinutes.abs();
    if (totalMin < 60) return '${totalMin}min';
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}min';
  }

  // ---------------------------------------------------------------------------
  // Status colors
  // ---------------------------------------------------------------------------

  /// Returns (statusColor, statusLabel, progress 0..1+)
  ({Color color, String label, double progress}) _status(
    DateTime predictedTime,
    double intervalMinutes,
  ) {
    final now = DateTime.now();
    final remaining = predictedTime.difference(now).inMinutes;
    final progress = 1.0 - (remaining / intervalMinutes).clamp(0.0, 1.0);

    if (remaining <= 0) {
      return (color: AppColors.rose, label: 'Overdue', progress: 1.0);
    }
    if (remaining <= intervalMinutes * 0.25) {
      return (color: AppColors.honey, label: 'Getting hungry', progress: progress);
    }
    return (color: AppColors.mint, label: 'Not hungry yet', progress: progress);
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final times = _recentFeedingTimes();
    final avgInterval = _averageIntervalMinutes(times);
    final defaultInterval = _ageBasedDefaultMinutes().toDouble();
    final intervalMinutes = avgInterval ?? defaultInterval;

    final lastFeeding = times.isNotEmpty ? times.last : null;
    final predictedNext = lastFeeding?.add(Duration(minutes: intervalMinutes.round()));

    return _card(
      context,
      child: lastFeeding == null
          ? _noDataView(intervalMinutes)
          : _predictionView(
              context,
              lastFeeding: lastFeeding,
              intervalMinutes: intervalMinutes,
              predictedNext: predictedNext!,
              hasEnoughData: avgInterval != null,
            ),
    );
  }

  Widget _noDataView(double defaultMinutes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'No feedings logged today.',
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Text(
          'Default interval: ${_formatDuration(Duration(minutes: defaultMinutes.round()))}',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _predictionView(
    BuildContext context, {
    required DateTime lastFeeding,
    required double intervalMinutes,
    required DateTime predictedNext,
    required bool hasEnoughData,
  }) {
    final now = DateTime.now();
    final status = _status(predictedNext, intervalMinutes);
    final remaining = predictedNext.difference(now);
    final countdownText = remaining.isNegative
        ? '${_formatDuration(remaining)} overdue'
        : '${_formatDuration(remaining)} left';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Info rows
        _infoRow('Last feeding', _formatTime(lastFeeding)),
        const SizedBox(height: 6),
        _infoRow(
          'Avg interval',
          hasEnoughData
              ? _formatDuration(Duration(minutes: intervalMinutes.round()))
              : '${_formatDuration(Duration(minutes: intervalMinutes.round()))} (default)',
        ),
        const SizedBox(height: 6),
        _infoRow('Next feeding', _formatTime(predictedNext)),
        const SizedBox(height: 12),

        // Progress bar
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 8,
            width: double.infinity,
            child: Stack(
              children: [
                // Track
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.lavender.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                // Fill
                FractionallySizedBox(
                  widthFactor: status.progress.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.mint, AppColors.honey, AppColors.rose],
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Status row
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: status.color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              status.label,
              style: AppTextStyles.labelMedium.copyWith(color: status.color),
            ),
            const Spacer(),
            Text(
              countdownText,
              style: AppTextStyles.labelMedium.copyWith(color: AppColors.onSurfaceVariant),
            ),
          ],
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodySmall.copyWith(color: AppColors.onSurfaceVariant)),
        Text(value, style: AppTextStyles.labelMedium),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Card wrapper
  // ---------------------------------------------------------------------------

  Widget _card(BuildContext context, {required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.lavender,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.lavender.withValues(alpha: 0.08),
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
                const FaIcon(FontAwesomeIcons.utensils, size: 16, color: AppColors.lavender),
                const SizedBox(width: 8),
                Text('Feeding Predictor', style: AppTextStyles.titleMedium),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.lavender.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.lavender.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    'AI',
                    style: AppTextStyles.labelSmall.copyWith(color: AppColors.lavender),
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
