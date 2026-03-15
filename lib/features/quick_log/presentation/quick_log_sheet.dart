import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'feeding_bottom_sheet.dart';
import 'sleep_bottom_sheet.dart';
import 'diaper_bottom_sheet.dart';

void showQuickLogSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => _QuickLogSheet(parentContext: context),
  );
}

class _QuickLogSheet extends StatelessWidget {
  final BuildContext parentContext;
  const _QuickLogSheet({required this.parentContext});

  void _open(BuildContext ctx, void Function(BuildContext) showFn) {
    Navigator.pop(ctx);
    showFn(parentContext);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).padding.bottom + 28),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // handle
          Container(
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: AppColors.onBackground.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          Text('Quick Log', style: AppTextStyles.titleLarge),
          const SizedBox(height: 4),
          Text(
            'What would you like to log?',
            style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              _LogOption(
                icon: '🤱',
                label: 'Feeding',
                color: AppColors.lavender,
                onTap: () => _open(context, showFeedingBottomSheet),
              ),
              const SizedBox(width: 12),
              _LogOption(
                icon: '💤',
                label: 'Sleep',
                color: AppColors.honey,
                onTap: () => _open(context, showSleepBottomSheet),
              ),
              const SizedBox(width: 12),
              _LogOption(
                icon: '🧷',
                label: 'Diaper',
                color: AppColors.mint,
                onTap: () => _open(context, showDiaperBottomSheet),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LogOption extends StatelessWidget {
  final String icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _LogOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.mediumImpact();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
          ),
          child: Column(
            children: [
              Text(icon, style: const TextStyle(fontSize: 32)),
              const SizedBox(height: 8),
              Text(
                label,
                style: AppTextStyles.labelMedium.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
