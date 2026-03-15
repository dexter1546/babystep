import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bottom_sheet_handle.dart';
import '../../../core/widgets/save_button.dart';
import '../data/models/medical_event.dart';
import '../domain/medical_provider.dart';

void showAddEventSheet(BuildContext context, {MedicalEvent? existing, MedicalService? service, DateTime? initialDate}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddEventSheet(existing: existing, service: service, initialDate: initialDate),
  );
}

class _AddEventSheet extends StatefulWidget {
  final MedicalEvent? existing;
  final MedicalService? service;
  final DateTime? initialDate;
  const _AddEventSheet({this.existing, this.service, this.initialDate});

  @override
  State<_AddEventSheet> createState() => _AddEventSheetState();
}

class _AddEventSheetState extends State<_AddEventSheet> {
  final _titleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  MedicalEventType _type = MedicalEventType.nurse;
  late DateTime _date;
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate ?? DateTime.now().add(const Duration(days: 7));
    if (widget.existing != null) {
      final e = widget.existing!;
      _titleCtrl.text = e.title;
      _notesCtrl.text = e.notes ?? '';
      _type = e.type;
      _date = e.dateTime;
      _time = TimeOfDay(hour: e.dateTime.hour, minute: e.dateTime.minute);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final service = widget.service;
    if (service == null) return;

    final dt = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
    final event = MedicalEvent(
      id: widget.existing?.id ?? '',
      title: _titleCtrl.text.trim(),
      dateTime: dt,
      type: _type,
      questions: widget.existing?.questions ?? [],
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
    );

    try {
      if (widget.existing != null) {
        await service.updateEvent(event);
      } else {
        await service.addEvent(event);
      }
      if (mounted) {
        FocusScope.of(context).unfocus();
        await Future.delayed(const Duration(milliseconds: 350));
        if (mounted) Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _fmtDate(DateTime d) =>
      '${d.year}. ${d.month.toString().padLeft(2, '0')}. ${d.day.toString().padLeft(2, '0')}.';

  String _fmtTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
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
            BottomSheetHandle(
                title: widget.existing != null ? 'Edit appointment' : 'New appointment'),
            Expanded(
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Type selector
                    Text('Type', style: AppTextStyles.labelLarge.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 10),
                    Row(
                      children: MedicalEventType.values.map((t) {
                        final selected = _type == t;
                        final color = _typeColor(t);
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              onTap: () => setState(() => _type = t),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? color.withValues(alpha: 0.15)
                                      : Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: selected ? color : Colors.transparent,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  t.label,
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: selected ? color : Theme.of(context).colorScheme.onSurfaceVariant,
                                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),

                    // Title
                    Text('Title', style: AppTextStyles.labelLarge.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        hintText: 'e.g. DTPa Vaccination',
                        filled: true,
                        fillColor: Theme.of(context).cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Date & Time
                    Text('Date & Time', style: AppTextStyles.labelLarge.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _PickerTile(
                            icon: FontAwesomeIcons.calendar,
                            label: _fmtDate(_date),
                            onTap: _pickDate,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _PickerTile(
                          icon: FontAwesomeIcons.clock,
                          label: _fmtTime(_time),
                          onTap: _pickTime,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Notes
                    Text('Notes (optional)', style: AppTextStyles.labelLarge.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Any notes…',
                        filled: true,
                        fillColor: Theme.of(context).cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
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

Color _typeColor(MedicalEventType type) => switch (type) {
  MedicalEventType.nurse  => AppColors.lavender,
  MedicalEventType.doctor => AppColors.rose,
};

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _PickerTile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FaIcon(icon, size: 14, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(label, style: AppTextStyles.bodyMedium),
          ],
        ),
      ),
    );
  }
}
