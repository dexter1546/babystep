import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/baby_profile.dart';
import '../domain/baby_provider.dart';

class BabySetupScreen extends ConsumerStatefulWidget {
  const BabySetupScreen({super.key});

  @override
  ConsumerState<BabySetupScreen> createState() => _BabySetupScreenState();
}

class _BabySetupScreenState extends ConsumerState<BabySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _lengthCtrl = TextEditingController();
  DateTime? _birthDate;
  BabyGender? _gender;
  bool _loading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _weightCtrl.dispose();
    _lengthCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: 'Select birth date',
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_birthDate == null) {
      setState(() => _errorMessage = 'Please select a birth date.');
      return;
    }
    if (_gender == null) {
      setState(() => _errorMessage = 'Please select a gender.');
      return;
    }
    setState(() { _loading = true; _errorMessage = null; });
    try {
      await ref.read(babyServiceProvider).addBaby(
        name: _nameCtrl.text.trim(),
        birthDate: _birthDate!,
        gender: _gender!,
        initialWeightKg: double.tryParse(_weightCtrl.text.replaceAll(',', '.')),
        initialLengthCm: double.tryParse(_lengthCtrl.text.replaceAll(',', '.')),
      );
      // Router redirect handles navigation automatically
    } catch (e, st) {
      debugPrint('addBaby error: $e\n$st');
      if (mounted) setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),

                // Header
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const FaIcon(FontAwesomeIcons.baby, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Text('BabyStep', style: AppTextStyles.headlineLarge),
                  ],
                ),
                const SizedBox(height: 40),

                Text('Add your baby', style: AppTextStyles.displayMedium),
                const SizedBox(height: 6),
                Text(
                  'You can add more babies later.',
                  style: AppTextStyles.bodyMedium.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 36),

                // Name
                Text('Baby\'s name', style: AppTextStyles.labelLarge),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Emma',
                    prefixIcon: FaIcon(FontAwesomeIcons.faceSmile, size: 18),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Name is required';
                    return null;
                  },
                ),
                const SizedBox(height: 28),

                // Birth date
                Text('Date of birth', style: AppTextStyles.labelLarge),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.4),
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        FaIcon(
                          FontAwesomeIcons.cakeCandles,
                          size: 18,
                          color: _birthDate != null
                              ? AppColors.primary
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _birthDate != null
                              ? _formatDate(_birthDate!)
                              : 'Select date',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: _birthDate != null
                                ? Theme.of(context).colorScheme.onSurface
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const Spacer(),
                        const FaIcon(FontAwesomeIcons.chevronRight, size: 14),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // Gender
                Text('Gender', style: AppTextStyles.labelLarge),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _GenderChip(
                      label: 'Boy',
                      icon: '👦',
                      color: const Color(0xFF7B8CDE),
                      selected: _gender == BabyGender.boy,
                      onTap: () => setState(() => _gender = BabyGender.boy),
                    ),
                    const SizedBox(width: 12),
                    _GenderChip(
                      label: 'Girl',
                      icon: '👧',
                      color: const Color(0xFFF4A7BB),
                      selected: _gender == BabyGender.girl,
                      onTap: () => setState(() => _gender = BabyGender.girl),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                // Weight & Length
                Text('Birth measurements', style: AppTextStyles.labelLarge),
                const SizedBox(height: 4),
                Text(
                  'Optional — you can add these later',
                  style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          hintText: '3.50',
                          labelText: 'Weight',
                          suffixText: 'kg',
                          prefixIcon: FaIcon(FontAwesomeIcons.weightScale, size: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lengthCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          hintText: '50.0',
                          labelText: 'Length',
                          suffixText: 'cm',
                          prefixIcon: FaIcon(FontAwesomeIcons.rulerVertical, size: 14),
                        ),
                      ),
                    ),
                  ],
                ),

                // Error
                if (_errorMessage != null) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const FaIcon(FontAwesomeIcons.circleExclamation, color: AppColors.error, size: 14),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 36),

                ElevatedButton(
                  onPressed: _loading ? null : _save,
                  child: _loading
                      ? const SizedBox(
                          width: 22, height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Text('Continue'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime d) =>
      '${d.year}. ${d.month.toString().padLeft(2, '0')}. ${d.day.toString().padLeft(2, '0')}.';
}

class _GenderChip extends StatelessWidget {
  final String label;
  final String icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _GenderChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.15) : Colors.transparent,
            border: Border.all(
              color: selected ? color : Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Text(icon, style: const TextStyle(fontSize: 28)),
              const SizedBox(height: 6),
              Text(
                label,
                style: AppTextStyles.labelMedium.copyWith(
                  color: selected ? color : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
