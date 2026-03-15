import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/baby_profile.dart';
import '../../baby/domain/baby_provider.dart';
import '../../growth/domain/growth_provider.dart';

class GrowthPercentileCard extends ConsumerWidget {
  const GrowthPercentileCard({super.key});

  // ── WHO simplified median tables (0-24 months) ────────────────────────────

  static const _boyWeightMedians = [
    3.3, 4.5, 5.6, 6.4, 7.0, 7.5, 7.9, 8.3, 8.6, 8.9, 9.2, 9.4, 9.6,
    9.9, 10.1, 10.3, 10.5, 10.7, 10.9, 11.1, 11.3, 11.5, 11.8, 12.0, 12.2,
  ];

  static const _girlWeightMedians = [
    3.2, 4.2, 5.1, 5.8, 6.4, 6.9, 7.3, 7.6, 7.9, 8.2, 8.5, 8.7, 8.9,
    9.2, 9.4, 9.6, 9.8, 10.0, 10.2, 10.4, 10.6, 10.9, 11.1, 11.3, 11.5,
  ];

  static const _boyLengthMedians = [
    49.9, 54.7, 58.4, 61.4, 63.9, 65.9, 67.6, 69.2, 70.6, 72.0, 73.3,
    74.5, 75.7, 76.9, 78.0, 79.1, 80.2, 81.2, 82.3, 83.2, 84.2, 85.1,
    86.0, 86.9, 87.8,
  ];

  static const _girlLengthMedians = [
    49.1, 53.7, 57.1, 59.8, 62.1, 64.0, 65.7, 67.3, 68.7, 70.1, 71.5,
    72.8, 74.0, 75.2, 76.4, 77.5, 78.6, 79.7, 80.7, 81.7, 82.7, 83.7,
    84.6, 85.5, 86.4,
  ];

  // ── Percentile calculation ────────────────────────────────────────────────

  static int _calculatePercentile(double value, double median) {
    final percentile = 50 + (value - median) / median * 100;
    return percentile.round().clamp(1, 99);
  }

  static int _ageInMonths(DateTime birthDate) {
    final now = DateTime.now();
    return ((now.difference(birthDate).inDays) / 30.44).floor();
  }

  static String _emoji(int percentile) {
    if (percentile > 75) return '\u{1F4C8}'; // 📈
    if (percentile < 25) return '\u{1F4C9}'; // 📉
    return '\u{1F4CA}'; // 📊
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final growthAsync = ref.watch(latestGrowthProvider);
    final baby = ref.watch(activeBabyProvider);

    return _card(
      context,
      child: growthAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Text(
          'Unable to load growth data.',
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.onSurfaceVariant,
          ),
        ),
        data: (entry) {
          if (entry == null ||
              baby == null ||
              (entry.weightKg == null && entry.lengthCm == null)) {
            return _noDataView();
          }

          final ageMonths = _ageInMonths(baby.birthDate).clamp(0, 24);
          final isBoy = baby.gender == BabyGender.boy;

          final weightMedians =
              isBoy ? _boyWeightMedians : _girlWeightMedians;
          final lengthMedians =
              isBoy ? _boyLengthMedians : _girlLengthMedians;

          final weightMedian = weightMedians[ageMonths];
          final lengthMedian = lengthMedians[ageMonths];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (entry.weightKg != null) ...[
                _percentileRow(
                  icon: FontAwesomeIcons.weightScale,
                  label: 'Weight',
                  value: '${entry.weightKg!.toStringAsFixed(1)} kg',
                  percentile: _calculatePercentile(
                    entry.weightKg!,
                    weightMedian,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (entry.lengthCm != null)
                _percentileRow(
                  icon: FontAwesomeIcons.ruler,
                  label: 'Length',
                  value: '${entry.lengthCm!.toStringAsFixed(1)} cm',
                  percentile: _calculatePercentile(
                    entry.lengthCm!,
                    lengthMedian,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // ── Sub-widgets ───────────────────────────────────────────────────────────

  Widget _noDataView() {
    return Text(
      'Log weight & length to see percentiles',
      style: AppTextStyles.bodyMedium.copyWith(
        color: AppColors.onSurfaceVariant,
      ),
    );
  }

  Widget _percentileRow({
    required IconData icon,
    required String label,
    required String value,
    required int percentile,
  }) {
    final emoji = _emoji(percentile);

    return Row(
      children: [
        FaIcon(icon, size: 14, color: AppColors.mint),
        const SizedBox(width: 8),
        Text(emoji, style: const TextStyle(fontSize: 16)),
        const SizedBox(width: 6),
        Text(
          '$label: $value',
          style: AppTextStyles.bodyMedium,
        ),
        const Spacer(),
        _percentileBadge(percentile),
      ],
    );
  }

  Widget _percentileBadge(int percentile) {
    final color = percentile > 75
        ? AppColors.mint
        : percentile < 25
            ? AppColors.honey
            : AppColors.lavender;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        'P$percentile',
        style: AppTextStyles.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ── Card wrapper ──────────────────────────────────────────────────────────

  Widget _card(BuildContext context, {required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.mint.withValues(alpha: 0.08),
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
                const FaIcon(
                  FontAwesomeIcons.chartLine,
                  size: 16,
                  color: AppColors.mint,
                ),
                const SizedBox(width: 8),
                Text('Growth Percentile', style: AppTextStyles.titleMedium),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.mint.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.mint.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'AI',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.mint,
                    ),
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
