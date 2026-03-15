import 'dart:async';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bottom_sheet_handle.dart';
import '../../../core/widgets/save_button.dart';
import '../../../data/models/feeding_log.dart';
import '../domain/log_provider.dart';

void showFeedingBottomSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _FeedingSheet(),
  );
}

class _FeedingSheet extends ConsumerStatefulWidget {
  const _FeedingSheet();

  @override
  ConsumerState<_FeedingSheet> createState() => _FeedingSheetState();
}

class _FeedingSheetState extends ConsumerState<_FeedingSheet> {
  FeedingType _selectedType = FeedingType.breastfeeding;
  bool _saving = false;

  // Breastfeeding state
  BreastSide _side = BreastSide.left;
  bool _timerRunning = false;
  int _seconds = 0;
  Timer? _timer;

  // Bottle state
  BottleContent _content = BottleContent.breastMilk;
  double _ml = 120;
  double? _mlConsumed; // null = drank everything
  int _scoops = 4;

  // Baby food state
  BabyFoodType? _foodType;
  double _grams = 80;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleTimer() {
    HapticFeedback.mediumImpact();
    setState(() {
      if (_timerRunning) {
        _timer?.cancel();
        _timerRunning = false;
      } else {
        _timerRunning = true;
        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          setState(() => _seconds++);
        });
      }
    });
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() { _timerRunning = false; _seconds = 0; });
  }

  String get _timeDisplay {
    final m = _seconds ~/ 60;
    final s = _seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final svc = ref.read(logServiceProvider);
      switch (_selectedType) {
        case FeedingType.breastfeeding:
          await svc.logFeeding(
            feedingType: 'breastfeeding',
            side: _side.name,
            durationSeconds: _seconds,
          );
        case FeedingType.bottle:
          await svc.logFeeding(
            feedingType: 'bottle',
            content: _content.name,
            ml: _ml.round(),
            mlConsumed: (_mlConsumed ?? _ml).round(),
            scoops: _content == BottleContent.formula ? _scoops : null,
          );
        case FeedingType.babyFood:
          await svc.logFeeding(
            feedingType: 'babyFood',
            foodType: _foodType?.name,
            grams: _grams.round(),
          );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const BottomSheetHandle(title: 'Feeding'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _TypeSelector(
                selected: _selectedType,
                onChanged: (t) => setState(() => _selectedType = t),
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: switch (_selectedType) {
                  FeedingType.breastfeeding => _BreastfeedingForm(
                      side: _side,
                      timerRunning: _timerRunning,
                      seconds: _seconds,
                      timeDisplay: _timeDisplay,
                      onSideChanged: (s) => setState(() => _side = s),
                      onToggleTimer: _toggleTimer,
                      onResetTimer: _resetTimer,
                    ),
                  FeedingType.bottle => _BottleForm(
                      content: _content,
                      ml: _ml,
                      mlConsumed: _mlConsumed,
                      scoops: _scoops,
                      onContentChanged: (c) => setState(() => _content = c),
                      onMlChanged: (v) => setState(() {
                        _ml = v;
                        // Reset consumed if it exceeds prepared
                        if (_mlConsumed != null && _mlConsumed! > v) {
                          _mlConsumed = v;
                        }
                      }),
                      onMlConsumedChanged: (v) => setState(() => _mlConsumed = v),
                      onScoopsChanged: (s) => setState(() => _scoops = s),
                    ),
                  FeedingType.babyFood => _BabyFoodForm(
                      foodType: _foodType,
                      grams: _grams,
                      onFoodTypeChanged: (t) => setState(() => _foodType = t),
                      onGramsChanged: (g) => setState(() => _grams = g),
                    ),
                },
              ),
            ),
            SaveButton(onPressed: _saving ? null : _save),
          ],
        ),
      ),
    );
  }
}

// ─── Type selector ─────────────────────────────────────────────────────────────

class _TypeSelector extends StatelessWidget {
  final FeedingType selected;
  final ValueChanged<FeedingType> onChanged;

  const _TypeSelector({required this.selected, required this.onChanged});

  static const _types = [
    (FeedingType.breastfeeding, '🤱', 'Breast'),
    (FeedingType.bottle, '🍼', 'Bottle'),
    (FeedingType.babyFood, '🥣', 'Food'),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: _types.map((e) {
        final isSelected = selected == e.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(e.$1);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.$2, style: const TextStyle(fontSize: 24)),
                  const SizedBox(height: 4),
                  Text(
                    e.$3,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: isSelected ? AppColors.primary : AppColors.onSurfaceVariant,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ─── Breastfeeding ─────────────────────────────────────────────────────────────

class _BreastfeedingForm extends StatelessWidget {
  final BreastSide side;
  final bool timerRunning;
  final int seconds;
  final String timeDisplay;
  final ValueChanged<BreastSide> onSideChanged;
  final VoidCallback onToggleTimer;
  final VoidCallback onResetTimer;

  const _BreastfeedingForm({
    required this.side,
    required this.timerRunning,
    required this.seconds,
    required this.timeDisplay,
    required this.onSideChanged,
    required this.onToggleTimer,
    required this.onResetTimer,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Which side?', style: AppTextStyles.titleMedium),
        const SizedBox(height: 12),
        Row(
          children: [
            _SideBtn(label: '← Left', side: BreastSide.left, selected: side, onTap: onSideChanged),
            const SizedBox(width: 10),
            _SideBtn(label: 'Both', side: BreastSide.both, selected: side, onTap: onSideChanged),
            const SizedBox(width: 10),
            _SideBtn(label: 'Right →', side: BreastSide.right, selected: side, onTap: onSideChanged),
          ],
        ),
        const SizedBox(height: 32),
        Center(
          child: Column(
            children: [
              Text('Timer', style: AppTextStyles.titleMedium),
              const SizedBox(height: 16),
              Text(
                timeDisplay,
                style: AppTextStyles.quickLogValue.copyWith(
                  color: timerRunning ? AppColors.primary : AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _TimerBtn(
                    label: timerRunning ? 'Pause' : (seconds > 0 ? 'Resume' : 'Start'),
                    icon: timerRunning ? FontAwesomeIcons.pause : FontAwesomeIcons.play,
                    color: AppColors.primary,
                    onTap: onToggleTimer,
                  ),
                  if (seconds > 0) ...[
                    const SizedBox(width: 16),
                    _TimerBtn(
                      label: 'Reset',
                      icon: FontAwesomeIcons.arrowRotateRight,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      onTap: onResetTimer,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SideBtn extends StatelessWidget {
  final String label;
  final BreastSide side;
  final BreastSide selected;
  final ValueChanged<BreastSide> onTap;

  const _SideBtn({required this.label, required this.side, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isSelected = side == selected;
    return Expanded(
      child: GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); onTap(side); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 56,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.rose.withValues(alpha: 0.15) : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isSelected ? AppColors.rose : Colors.transparent, width: 1.5),
          ),
          child: Center(
            child: Text(label, style: AppTextStyles.labelMedium.copyWith(
              color: isSelected ? AppColors.rose : AppColors.onSurfaceVariant,
            )),
          ),
        ),
      ),
    );
  }
}

class _TimerBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _TimerBtn({required this.label, required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(icon, color: color, size: 16),
            const SizedBox(width: 8),
            Text(label, style: AppTextStyles.labelLarge.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}

// ─── Bottle ────────────────────────────────────────────────────────────────────

class _BottleForm extends StatelessWidget {
  final BottleContent content;
  final double ml;
  final double? mlConsumed;
  final int scoops;
  final ValueChanged<BottleContent> onContentChanged;
  final ValueChanged<double> onMlChanged;
  final ValueChanged<double?> onMlConsumedChanged;
  final ValueChanged<int> onScoopsChanged;

  static const _quickAmounts = [60, 90, 120, 150, 180, 210];

  const _BottleForm({
    required this.content,
    required this.ml,
    required this.mlConsumed,
    required this.scoops,
    required this.onContentChanged,
    required this.onMlChanged,
    required this.onMlConsumedChanged,
    required this.onScoopsChanged,
  });

  @override
  Widget build(BuildContext context) {
    final color = content == BottleContent.breastMilk ? AppColors.rose : AppColors.lavender;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Content', style: AppTextStyles.titleMedium),
        const SizedBox(height: 12),
        Row(
          children: [
            _ContentBtn(
              label: '🍼 Breast milk',
              selected: content == BottleContent.breastMilk,
              color: AppColors.rose,
              onTap: () => onContentChanged(BottleContent.breastMilk),
            ),
            const SizedBox(width: 12),
            _ContentBtn(
              label: '🥛 Formula',
              selected: content == BottleContent.formula,
              color: AppColors.lavender,
              onTap: () => onContentChanged(BottleContent.formula),
            ),
          ],
        ),
        const SizedBox(height: 28),
        _SliderSection(
          label: 'Amount',
          value: '${ml.round()} ml',
          child: Slider(
            value: ml,
            min: 10,
            max: 300,
            divisions: 58,
            activeColor: color,
            onChanged: onMlChanged,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _quickAmounts.map((amount) {
            final isSelected = ml.round() == amount;
            return GestureDetector(
              onTap: () { HapticFeedback.selectionClick(); onMlChanged(amount.toDouble()); },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 130),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? color.withValues(alpha: 0.15) : AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isSelected ? color : Colors.transparent, width: 1.5),
                ),
                child: Text(
                  '$amount ml',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: isSelected ? color : AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        // Consumed amount
        Row(
          children: [
            Text('Actually consumed', style: AppTextStyles.titleMedium),
            const Spacer(),
            if (mlConsumed != null)
              GestureDetector(
                onTap: () => onMlConsumedChanged(null),
                child: Text('Reset',
                  style: AppTextStyles.labelSmall.copyWith(color: color)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (mlConsumed == null)
          Text('Same as prepared (${ml.round()} ml)',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.onSurfaceVariant)),
        if (mlConsumed != null)
          _SliderSection(
            label: '',
            value: '${mlConsumed!.round()} ml',
            child: Slider(
              value: mlConsumed!,
              min: 0,
              max: ml,
              divisions: (ml / 5).round().clamp(1, 100),
              activeColor: color,
              onChanged: onMlConsumedChanged,
            ),
          ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ConsumedChip(label: 'All', value: null, current: mlConsumed, color: color, onTap: () => onMlConsumedChanged(null)),
            _ConsumedChip(label: '¾', value: ml * 0.75, current: mlConsumed, color: color, onTap: () => onMlConsumedChanged(ml * 0.75)),
            _ConsumedChip(label: '½', value: ml * 0.5, current: mlConsumed, color: color, onTap: () => onMlConsumedChanged(ml * 0.5)),
            _ConsumedChip(label: '¼', value: ml * 0.25, current: mlConsumed, color: color, onTap: () => onMlConsumedChanged(ml * 0.25)),
            _ConsumedChip(label: 'None', value: 0, current: mlConsumed, color: color, onTap: () => onMlConsumedChanged(0)),
          ],
        ),
        if (content == BottleContent.formula) ...[
          const SizedBox(height: 28),
          Text('Number of scoops', style: AppTextStyles.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(8, (i) {
              final n = i + 1;
              final isSelected = scoops == n;
              return GestureDetector(
                onTap: () { HapticFeedback.selectionClick(); onScoopsChanged(n); },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 130),
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.lavender : AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text('$n', style: AppTextStyles.titleLarge.copyWith(
                      color: isSelected ? Colors.white : AppColors.onSurface,
                    )),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lavender.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const FaIcon(FontAwesomeIcons.calculator, color: AppColors.lavender, size: 16),
                const SizedBox(width: 10),
                Text('Estimated total:', style: AppTextStyles.bodyMedium),
                const Spacer(),
                Text(
                  '~${ml.round() + scoops * 5} ml',
                  style: AppTextStyles.titleMedium.copyWith(color: AppColors.lavender),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ContentBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _ContentBtn({required this.label, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); onTap(); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 56,
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.12) : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? color : Colors.transparent, width: 1.5),
          ),
          child: Center(
            child: Text(label, style: AppTextStyles.labelLarge.copyWith(
              color: selected ? color : AppColors.onSurfaceVariant,
            )),
          ),
        ),
      ),
    );
  }
}

// ─── Baby food ─────────────────────────────────────────────────────────────────

class _BabyFoodForm extends StatelessWidget {
  final BabyFoodType? foodType;
  final double grams;
  final ValueChanged<BabyFoodType> onFoodTypeChanged;
  final ValueChanged<double> onGramsChanged;

  const _BabyFoodForm({
    required this.foodType,
    required this.grams,
    required this.onFoodTypeChanged,
    required this.onGramsChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('What did they eat?', style: AppTextStyles.titleMedium),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 4,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.85,
          children: BabyFoodType.values.map((type) {
            final isSelected = foodType == type;
            return GestureDetector(
              onTap: () { HapticFeedback.selectionClick(); onFoodTypeChanged(type); },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 130),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.mint.withValues(alpha: 0.15) : AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: isSelected ? AppColors.mint : Colors.transparent, width: 1.5),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(type.emoji, style: const TextStyle(fontSize: 24)),
                    const SizedBox(height: 4),
                    Text(
                      type.label,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: isSelected ? AppColors.mint : AppColors.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        _SliderSection(
          label: 'Amount',
          value: '${grams.round()} g',
          child: Slider(
            value: grams,
            min: 10,
            max: 250,
            divisions: 48,
            activeColor: AppColors.mint,
            onChanged: onGramsChanged,
          ),
        ),
      ],
    );
  }
}

// ─── Shared ────────────────────────────────────────────────────────────────────

class _SliderSection extends StatelessWidget {
  final String label;
  final String value;
  final Widget child;

  const _SliderSection({required this.label, required this.value, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppTextStyles.titleMedium),
            Text(value, style: AppTextStyles.titleLarge.copyWith(color: AppColors.primary)),
          ],
        ),
        child,
      ],
    );
  }
}

class _ConsumedChip extends StatelessWidget {
  final String label;
  final double? value; // null = "All" (same as prepared)
  final double? current;
  final Color color;
  final VoidCallback onTap;

  const _ConsumedChip({
    required this.label,
    required this.value,
    required this.current,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = (value == null && current == null) ||
        (value != null && current != null && (current! - value!).abs() < 1);
    return GestureDetector(
      onTap: () { HapticFeedback.selectionClick(); onTap(); },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.15) : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color : Colors.transparent, width: 1.5),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(
            color: isSelected ? color : AppColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
