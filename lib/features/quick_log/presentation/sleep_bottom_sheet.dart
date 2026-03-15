import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bottom_sheet_handle.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/models/sleep_log.dart';
import '../domain/log_provider.dart';

void showSleepBottomSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SleepSheet(),
  );
}

class _SleepSheet extends ConsumerStatefulWidget {
  const _SleepSheet();

  @override
  ConsumerState<_SleepSheet> createState() => _SleepSheetState();
}

class _SleepSheetState extends ConsumerState<_SleepSheet> {
  SleepEventType _eventType = SleepEventType.fellAsleep;
  bool _isNow = true;
  bool _saving = false;
  TimeOfDay _manualTime = TimeOfDay.now();

  static const _sleepQuickTimes = ['20:00', '20:30', '21:00', '21:30', '22:00'];
  static const _wakeQuickTimes = ['05:00', '05:30', '06:00', '06:30', '07:00', '07:30'];

  List<String> get _quickTimes =>
      _eventType == SleepEventType.fellAsleep ? _sleepQuickTimes : _wakeQuickTimes;

  String get _confirmText {
    final action = _eventType == SleepEventType.fellAsleep ? 'fell asleep' : 'woke up';
    final timeStr = _isNow ? _fmt(TimeOfDay.now()) : _fmt(_manualTime);
    return 'Baby $action at $timeStr';
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _manualTime,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _manualTime = picked);
  }

  void _applyQuickTime(String timeStr) {
    final parts = timeStr.split(':');
    setState(() {
      _isNow = false;
      _manualTime = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    });
    HapticFeedback.selectionClick();
  }

  DateTime _resolvedTime() {
    if (_isNow) return DateTime.now();
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, _manualTime.hour, _manualTime.minute);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(logServiceProvider).logSleep(
        eventType: _eventType.name,
        time: _resolvedTime(),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const BottomSheetHandle(title: 'Sleep'),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _EventBtn(
                          emoji: '💤',
                          label: 'Fell asleep',
                          selected: _eventType == SleepEventType.fellAsleep,
                          color: AppColors.lavender,
                          onTap: () => setState(() => _eventType = SleepEventType.fellAsleep),
                        ),
                        const SizedBox(width: 12),
                        _EventBtn(
                          emoji: '☀️',
                          label: 'Woke up',
                          selected: _eventType == SleepEventType.wokeUp,
                          color: AppColors.honey,
                          onTap: () => setState(() => _eventType = SleepEventType.wokeUp),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text('When?', style: AppTextStyles.titleMedium),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _TimeToggle(
                          label: 'Now',
                          sublabel: _fmt(TimeOfDay.now()),
                          selected: _isNow,
                          onTap: () => setState(() => _isNow = true),
                        ),
                        const SizedBox(width: 12),
                        _TimeToggle(
                          label: 'Later',
                          sublabel: _isNow ? 'Select time' : _fmt(_manualTime),
                          selected: !_isNow,
                          onTap: () => setState(() => _isNow = false),
                        ),
                      ],
                    ),
                    if (!_isNow) ...[
                      const SizedBox(height: 24),
                      GestureDetector(
                        onTap: _pickTime,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.primary, width: 1.5),
                          ),
                          child: Column(
                            children: [
                              Text(_fmt(_manualTime), style: AppTextStyles.quickLogValue),
                              const SizedBox(height: 4),
                              Text('Tap to change', style: AppTextStyles.bodySmall),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('Quick time', style: AppTextStyles.labelMedium.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _quickTimes.map((t) {
                          final isSelected = !_isNow && _fmt(_manualTime) == t;
                          return GestureDetector(
                            onTap: () => _applyQuickTime(t),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 130),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: isSelected ? AppColors.honey.withValues(alpha: 0.2) : AppColors.surfaceVariant,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: isSelected ? AppColors.honey : Colors.transparent, width: 1.5),
                              ),
                              child: Text(t, style: AppTextStyles.labelMedium.copyWith(
                                color: isSelected ? AppColors.onAccent : AppColors.onSurfaceVariant,
                              )),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.mint.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const FaIcon(FontAwesomeIcons.circleCheck, color: AppColors.mint, size: 18),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(_confirmText, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.mint)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            SaveButton(onPressed: _saving ? null : _save),
          ],
        ),
      ),
    );
  }
}

class _EventBtn extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _EventBtn({required this.emoji, required this.label, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); onTap(); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 80,
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.12) : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? color : Colors.transparent, width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(height: 6),
              Text(label, style: AppTextStyles.labelLarge.copyWith(
                color: selected ? color : AppColors.onSurfaceVariant,
              )),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeToggle extends StatelessWidget {
  final String label;
  final String sublabel;
  final bool selected;
  final VoidCallback onTap;

  const _TimeToggle({required this.label, required this.sublabel, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); onTap(); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary.withValues(alpha: 0.1) : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? AppColors.primary : Colors.transparent, width: 1.5),
          ),
          child: Column(
            children: [
              Text(label, style: AppTextStyles.titleMedium.copyWith(
                color: selected ? AppColors.primary : AppColors.onSurface,
              )),
              const SizedBox(height: 2),
              Text(sublabel, style: AppTextStyles.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
