import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../domain/notification_service.dart';

void showNotificationSettingsSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _NotifSheet(),
  );
}

class _NotifSheet extends ConsumerWidget {
  const _NotifSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(notifSettingsProvider);
    final notifier = ref.read(notifSettingsProvider.notifier);
    final service = ref.read(notifServiceProvider);
    final cs = Theme.of(context).colorScheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            // Handle + title
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 36, height: 4,
                      decoration: BoxDecoration(
                        color: cs.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    const FaIcon(FontAwesomeIcons.bell, size: 18, color: AppColors.honey),
                    const SizedBox(width: 10),
                    Text('Notifications', style: AppTextStyles.headlineMedium),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  children: [
                    // Feeding reminder
                    _NotifTile(
                      icon: FontAwesomeIcons.utensils,
                      color: AppColors.lavender,
                      title: 'Feeding reminder',
                      subtitle: 'Every ${settings.feedingIntervalMin} min after last feeding',
                      value: settings.feedingReminder,
                      onChanged: (v) async {
                        await notifier.update(settings.copyWith(feedingReminder: v));
                        if (v) {
                          await service.scheduleFeedingReminder(minutesFromNow: settings.feedingIntervalMin);
                        } else {
                          await service.cancelFeeding();
                        }
                      },
                    ),
                    if (settings.feedingReminder) ...[
                      _IntervalSelector(
                        label: 'Interval',
                        value: settings.feedingIntervalMin,
                        options: const [90, 120, 150, 180, 210, 240],
                        unit: 'min',
                        color: AppColors.lavender,
                        onChanged: (v) async {
                          await notifier.update(settings.copyWith(feedingIntervalMin: v));
                          await service.scheduleFeedingReminder(minutesFromNow: v);
                        },
                      ),
                    ],
                    const SizedBox(height: 8),

                    // Sleep reminder
                    _NotifTile(
                      icon: FontAwesomeIcons.moon,
                      color: AppColors.honey,
                      title: 'Sleep reminder',
                      subtitle: 'When baby is predicted to be tired',
                      value: settings.sleepReminder,
                      onChanged: (v) => notifier.update(settings.copyWith(sleepReminder: v)),
                    ),
                    const SizedBox(height: 8),

                    // Diaper reminder
                    _NotifTile(
                      icon: FontAwesomeIcons.clock,
                      color: AppColors.mint,
                      title: 'Diaper check',
                      subtitle: 'Every ${settings.diaperIntervalMin} min',
                      value: settings.diaperReminder,
                      onChanged: (v) async {
                        await notifier.update(settings.copyWith(diaperReminder: v));
                        if (v) {
                          await service.scheduleDiaperReminder(minutesFromNow: settings.diaperIntervalMin);
                        } else {
                          await service.cancelDiaper();
                        }
                      },
                    ),
                    if (settings.diaperReminder) ...[
                      _IntervalSelector(
                        label: 'Interval',
                        value: settings.diaperIntervalMin,
                        options: const [120, 150, 180, 210, 240],
                        unit: 'min',
                        color: AppColors.mint,
                        onChanged: (v) async {
                          await notifier.update(settings.copyWith(diaperIntervalMin: v));
                          await service.scheduleDiaperReminder(minutesFromNow: v);
                        },
                      ),
                    ],
                    const SizedBox(height: 8),

                    // Morning briefing
                    _NotifTile(
                      icon: FontAwesomeIcons.sun,
                      color: AppColors.rose,
                      title: 'Morning briefing',
                      subtitle: 'Daily summary at ${settings.morningHour}:00',
                      value: settings.morningBriefing,
                      onChanged: (v) async {
                        await notifier.update(settings.copyWith(morningBriefing: v));
                        if (v) {
                          await service.scheduleMorningBriefing(hour: settings.morningHour);
                        } else {
                          await service.cancelMorning();
                        }
                      },
                    ),
                    if (settings.morningBriefing) ...[
                      _IntervalSelector(
                        label: 'Time',
                        value: settings.morningHour,
                        options: const [5, 6, 7, 8, 9, 10],
                        unit: ':00',
                        color: AppColors.rose,
                        onChanged: (v) async {
                          await notifier.update(settings.copyWith(morningHour: v));
                          await service.scheduleMorningBriefing(hour: v);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _NotifTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        leading: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(child: FaIcon(icon, size: 15, color: color)),
        ),
        title: Text(title, style: AppTextStyles.titleMedium),
        subtitle: Text(subtitle, style: AppTextStyles.bodySmall.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant)),
        trailing: Switch(
          value: value,
          activeThumbColor: color,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _IntervalSelector extends StatelessWidget {
  final String label;
  final int value;
  final List<int> options;
  final String unit;
  final Color color;
  final ValueChanged<int> onChanged;

  const _IntervalSelector({
    required this.label,
    required this.value,
    required this.options,
    required this.unit,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(52, 4, 16, 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: options.map((opt) {
          final selected = opt == value;
          return GestureDetector(
            onTap: () => onChanged(opt),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 130),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? color.withValues(alpha: 0.15) : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? color : Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Text(
                '$opt$unit',
                style: AppTextStyles.labelSmall.copyWith(
                  color: selected ? color : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
