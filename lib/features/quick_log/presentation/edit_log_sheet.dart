import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/feeding_log.dart';
import '../domain/log_provider.dart';

void showEditLogSheet(BuildContext context, Map<String, dynamic> log) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _EditLogSheet(log: log),
  );
}

class _EditLogSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic> log;
  const _EditLogSheet({required this.log});

  @override
  ConsumerState<_EditLogSheet> createState() => _EditLogSheetState();
}

class _EditLogSheetState extends ConsumerState<_EditLogSheet> {
  late DateTime _timestamp;
  bool _saving = false;

  // Feeding — breastfeeding
  late BreastSide _side;
  late int _durationSeconds;

  // Feeding — bottle
  late BottleContent _content;
  late double _ml;
  late int _scoops;

  // Feeding — babyFood
  BabyFoodType? _foodType;
  late double _grams;

  // Sleep
  late String _eventType;

  @override
  void initState() {
    super.initState();
    final ts = widget.log['timestamp'];
    _timestamp = ts is Timestamp ? ts.toDate() : DateTime.now();

    // Feeding init
    _side = BreastSide.values.firstWhere(
      (s) => s.name == widget.log['side'],
      orElse: () => BreastSide.left,
    );
    _durationSeconds = (widget.log['durationSeconds'] ?? 0) as int;
    _content = BottleContent.values.firstWhere(
      (c) => c.name == widget.log['content'],
      orElse: () => BottleContent.breastMilk,
    );
    _ml = ((widget.log['ml'] ?? 120) as num).toDouble();
    _scoops = (widget.log['scoops'] ?? 4) as int;
    _foodType = BabyFoodType.values.where((t) => t.name == widget.log['foodType']).firstOrNull;
    _grams = ((widget.log['grams'] ?? 80) as num).toDouble();

    // Sleep init
    _eventType = widget.log['eventType'] ?? 'fellAsleep';
  }

  String get _type => widget.log['type'] as String;
  String get _feedingType => widget.log['feedingType'] as String? ?? '';
  String get _logId => widget.log['id'] as String;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final svc = ref.read(logServiceProvider);
      final Map<String, dynamic> data = {
        'timestamp': Timestamp.fromDate(_timestamp),
      };
      if (_type == 'feeding') {
        if (_feedingType == 'breastfeeding') {
          data['side'] = _side.name;
          data['durationSeconds'] = _durationSeconds;
        } else if (_feedingType == 'bottle') {
          data['content'] = _content.name;
          data['ml'] = _ml.round();
          if (_content == BottleContent.formula) data['scoops'] = _scoops;
        } else if (_feedingType == 'babyFood') {
          if (_foodType != null) data['foodType'] = _foodType!.name;
          data['grams'] = _grams.round();
        }
      } else if (_type == 'sleep') {
        data['eventType'] = _eventType;
      }
      await svc.updateLog(_logId, data);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete log'),
        content: const Text('Are you sure you want to delete this entry?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await ref.read(logServiceProvider).deleteLog(_logId);
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_timestamp),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _timestamp = DateTime(
          _timestamp.year, _timestamp.month, _timestamp.day,
          picked.hour, picked.minute,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            // Handle
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: AppColors.onBackground.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 16, 4),
              child: Row(
                children: [
                  Text('Edit log', style: AppTextStyles.titleLarge),
                  const Spacer(),
                  IconButton(
                    icon: const FaIcon(FontAwesomeIcons.trashCan, color: AppColors.error, size: 18),
                    onPressed: _delete,
                    tooltip: 'Delete',
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Time picker
                    _SectionLabel('Time'),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _pickTime,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const FaIcon(FontAwesomeIcons.clock, color: AppColors.primary, size: 16),
                            const SizedBox(width: 12),
                            Text(
                              '${_timestamp.hour.toString().padLeft(2, '0')}:${_timestamp.minute.toString().padLeft(2, '0')}',
                              style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary),
                            ),
                            const Spacer(),
                            Text('Tap to change', style: AppTextStyles.bodySmall),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Type-specific fields
                    if (_type == 'feeding' && _feedingType == 'breastfeeding') ..._buildBreastFields(),
                    if (_type == 'feeding' && _feedingType == 'bottle') ..._buildBottleFields(),
                    if (_type == 'feeding' && _feedingType == 'babyFood') ..._buildBabyFoodFields(),
                    if (_type == 'sleep') ..._buildSleepFields(),
                    if (_type == 'diaper')
                      Center(
                        child: Text('Nothing to edit for a diaper change.',
                          style: AppTextStyles.bodyMedium.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Text('Save changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBreastFields() => [
    _SectionLabel('Side'),
    const SizedBox(height: 8),
    Row(
      children: BreastSide.values.map((s) {
        final labels = {BreastSide.left: '← Left', BreastSide.both: 'Both', BreastSide.right: 'Right →'};
        final isSelected = _side == s;
        return Expanded(
          child: GestureDetector(
            onTap: () { HapticFeedback.selectionClick(); setState(() => _side = s); },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.only(right: 8),
              height: 48,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.rose.withValues(alpha: 0.15) : AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isSelected ? AppColors.rose : Colors.transparent, width: 1.5),
              ),
              child: Center(child: Text(labels[s]!, style: AppTextStyles.labelMedium.copyWith(
                color: isSelected ? AppColors.rose : AppColors.onSurfaceVariant,
              ))),
            ),
          ),
        );
      }).toList(),
    ),
    const SizedBox(height: 24),
    _SectionLabel('Duration'),
    const SizedBox(height: 8),
    _DurationPicker(
      seconds: _durationSeconds,
      onChanged: (s) => setState(() => _durationSeconds = s),
    ),
  ];

  List<Widget> _buildBottleFields() => [
    _SectionLabel('Content'),
    const SizedBox(height: 8),
    Row(
      children: BottleContent.values.map((c) {
        final labels = {BottleContent.breastMilk: '🍼 Breast milk', BottleContent.formula: '🥛 Formula'};
        final colors = {BottleContent.breastMilk: AppColors.rose, BottleContent.formula: AppColors.lavender};
        final isSelected = _content == c;
        final color = colors[c]!;
        return Expanded(
          child: GestureDetector(
            onTap: () { HapticFeedback.selectionClick(); setState(() => _content = c); },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: const EdgeInsets.only(right: 8),
              height: 48,
              decoration: BoxDecoration(
                color: isSelected ? color.withValues(alpha: 0.12) : AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isSelected ? color : Colors.transparent, width: 1.5),
              ),
              child: Center(child: Text(labels[c]!, style: AppTextStyles.labelMedium.copyWith(
                color: isSelected ? color : AppColors.onSurfaceVariant,
              ))),
            ),
          ),
        );
      }).toList(),
    ),
    const SizedBox(height: 24),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _SectionLabel('Amount'),
        Text('${_ml.round()} ml', style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary)),
      ],
    ),
    Slider(
      value: _ml, min: 10, max: 300, divisions: 58,
      activeColor: _content == BottleContent.breastMilk ? AppColors.rose : AppColors.lavender,
      onChanged: (v) => setState(() => _ml = v),
    ),
    if (_content == BottleContent.formula) ...[
      const SizedBox(height: 16),
      _SectionLabel('Scoops'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8, runSpacing: 8,
        children: List.generate(8, (i) {
          final n = i + 1;
          final isSelected = _scoops == n;
          return GestureDetector(
            onTap: () { HapticFeedback.selectionClick(); setState(() => _scoops = n); },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 130),
              width: 52, height: 52,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.lavender : AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(child: Text('$n', style: AppTextStyles.titleMedium.copyWith(
                color: isSelected ? Colors.white : AppColors.onSurface,
              ))),
            ),
          );
        }),
      ),
    ],
  ];

  List<Widget> _buildBabyFoodFields() => [
    _SectionLabel('Food type'),
    const SizedBox(height: 8),
    GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 4,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.85,
      children: BabyFoodType.values.map((type) {
        final isSelected = _foodType == type;
        return GestureDetector(
          onTap: () { HapticFeedback.selectionClick(); setState(() => _foodType = type); },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 130),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.mint.withValues(alpha: 0.15) : AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isSelected ? AppColors.mint : Colors.transparent, width: 1.5),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(type.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(height: 3),
                Text(type.label, style: AppTextStyles.labelSmall.copyWith(
                  color: isSelected ? AppColors.mint : AppColors.onSurfaceVariant,
                ), textAlign: TextAlign.center, maxLines: 2),
              ],
            ),
          ),
        );
      }).toList(),
    ),
    const SizedBox(height: 16),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _SectionLabel('Amount'),
        Text('${_grams.round()} g', style: AppTextStyles.titleMedium.copyWith(color: AppColors.primary)),
      ],
    ),
    Slider(value: _grams, min: 10, max: 250, divisions: 48, activeColor: AppColors.mint,
      onChanged: (v) => setState(() => _grams = v)),
  ];

  List<Widget> _buildSleepFields() => [
    _SectionLabel('Event'),
    const SizedBox(height: 8),
    Row(
      children: [
        _EventChip(emoji: '💤', label: 'Fell asleep', value: 'fellAsleep', selected: _eventType, color: AppColors.lavender, onTap: (v) => setState(() => _eventType = v)),
        const SizedBox(width: 12),
        _EventChip(emoji: '☀️', label: 'Woke up', value: 'wokeUp', selected: _eventType, color: AppColors.honey, onTap: (v) => setState(() => _eventType = v)),
      ],
    ),
  ];
}

// ── Helpers ───────────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(text, style: AppTextStyles.labelLarge);
}

class _EventChip extends StatelessWidget {
  final String emoji, label, value, selected;
  final Color color;
  final ValueChanged<String> onTap;

  const _EventChip({required this.emoji, required this.label, required this.value, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isSelected = value == selected;
    return Expanded(
      child: GestureDetector(
        onTap: () { HapticFeedback.selectionClick(); onTap(value); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 68,
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.12) : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isSelected ? color : Colors.transparent, width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(height: 4),
              Text(label, style: AppTextStyles.labelMedium.copyWith(color: isSelected ? color : AppColors.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DurationPicker extends StatelessWidget {
  final int seconds;
  final ValueChanged<int> onChanged;

  const _DurationPicker({required this.seconds, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return Row(
      children: [
        _NumScroll(label: 'min', value: m, min: 0, max: 120, onChanged: (v) => onChanged(v * 60 + s)),
        const SizedBox(width: 8),
        Text(':', style: AppTextStyles.titleLarge.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(width: 8),
        _NumScroll(label: 'sec', value: s, min: 0, max: 59, onChanged: (v) => onChanged(m * 60 + v)),
      ],
    );
  }
}

class _NumScroll extends StatelessWidget {
  final String label;
  final int value, min, max;
  final ValueChanged<int> onChanged;

  const _NumScroll({required this.label, required this.value, required this.min, required this.max, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          icon: const FaIcon(FontAwesomeIcons.chevronUp, size: 14),
          onPressed: value < max ? () { HapticFeedback.selectionClick(); onChanged(value + 1); } : null,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 32),
        ),
        Container(
          width: 64, height: 52,
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(value.toString().padLeft(2, '0'), style: AppTextStyles.titleLarge),
          ),
        ),
        Text(label, style: AppTextStyles.labelSmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        IconButton(
          icon: const FaIcon(FontAwesomeIcons.chevronDown, size: 14),
          onPressed: value > min ? () { HapticFeedback.selectionClick(); onChanged(value - 1); } : null,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 32),
        ),
      ],
    );
  }
}
