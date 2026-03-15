import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../domain/lock_provider.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _pin = '';
  bool _error = false;
  bool _showPin = false;
  int _bioFails = 0;

  @override
  void initState() {
    super.initState();
    final lockState = ref.read(lockProvider);
    if (lockState.biometricsEnabled) {
      _showPin = false;
      _tryBiometrics();
    } else {
      _showPin = true;
    }
  }

  Future<void> _tryBiometrics() async {
    final ok = await ref.read(lockProvider.notifier).authenticateWithBiometrics();
    if (!ok && mounted) {
      _bioFails++;
      if (_bioFails >= 3) {
        setState(() => _showPin = true);
      }
    }
  }

  Future<void> _onDigit(String digit) async {
    HapticFeedback.lightImpact();
    if (_pin.length >= 4) return;
    setState(() { _pin += digit; _error = false; });

    if (_pin.length == 4) {
      final ok = await ref.read(lockProvider.notifier).verifyPin(_pin);
      if (!ok && mounted) {
        HapticFeedback.heavyImpact();
        setState(() { _error = true; _pin = ''; });
      }
    }
  }

  void _onDelete() {
    if (_pin.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() { _pin = _pin.substring(0, _pin.length - 1); _error = false; });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lockState = ref.watch(lockProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: _showPin ? _buildPinMode(cs, lockState) : _buildBioMode(cs),
        ),
      ),
    );
  }

  Widget _buildBioMode(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
              color: AppColors.lavender.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Center(
              child: Icon(Icons.fingerprint, size: 44, color: AppColors.lavender),
            ),
          ),
          const SizedBox(height: 24),
          Text('Unlock BabyStep', style: AppTextStyles.headlineMedium.copyWith(color: cs.onSurface)),
          const SizedBox(height: 8),
          Text('Use biometrics to unlock',
              style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 32),
          GestureDetector(
            onTap: _tryBiometrics,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.lavender.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.lavender.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fingerprint, size: 20, color: AppColors.lavender),
                  const SizedBox(width: 8),
                  Text('Try again', style: AppTextStyles.labelLarge.copyWith(color: AppColors.lavender)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 40),
          TextButton(
            onPressed: () => setState(() => _showPin = true),
            child: Text('Use PIN instead',
                style: AppTextStyles.labelLarge.copyWith(color: cs.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }

  Widget _buildPinMode(ColorScheme cs, AppLockState lockState) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🔒', style: TextStyle(fontSize: 32)),
        const SizedBox(height: 16),
        Text('Enter PIN', style: AppTextStyles.headlineMedium.copyWith(color: cs.onSurface)),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _error
              ? Text('Wrong PIN', key: const ValueKey('err'),
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.rose))
              : Text('Enter your 4-digit PIN', key: const ValueKey('hint'),
                  style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
        ),
        const SizedBox(height: 24),

        // PIN dots
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(4, (i) {
            final filled = i < _pin.length;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 14, height: 14,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _error ? AppColors.rose : filled ? AppColors.lavender : cs.outlineVariant,
              ),
            );
          }),
        ),
        const SizedBox(height: 28),

        // Numpad (compact)
        SizedBox(
          width: 240,
          child: Column(
            children: [
              for (int row = 0; row < 4; row++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: row < 3
                        ? List.generate(3, (c) {
                            final d = '${row * 3 + c + 1}';
                            return _NumKey(label: d, onTap: () => _onDigit(d));
                          })
                        : [
                            if (lockState.biometricsEnabled)
                              _NumKey(icon: Icons.fingerprint, onTap: () {
                                setState(() => _showPin = false);
                                _tryBiometrics();
                              })
                            else
                              const SizedBox(width: 56, height: 56),
                            _NumKey(label: '0', onTap: () => _onDigit('0')),
                            _NumKey(icon: Icons.backspace_outlined, onTap: _onDelete),
                          ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NumKey extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  const _NumKey({this.label, this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56, height: 56,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: icon != null
              ? Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurface)
              : Text(label!, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}
