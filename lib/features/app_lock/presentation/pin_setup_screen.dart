import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../domain/lock_provider.dart';

/// Bottom sheet for setting up or changing PIN.
void showPinSetupSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _PinSetupSheet(),
  );
}

class _PinSetupSheet extends ConsumerStatefulWidget {
  const _PinSetupSheet();

  @override
  ConsumerState<_PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends ConsumerState<_PinSetupSheet> {
  String _pin = '';
  String? _firstPin; // null = entering first time, non-null = confirming
  bool _error = false;
  bool _canBiometrics = false;

  @override
  void initState() {
    super.initState();
    _checkBio();
  }

  Future<void> _checkBio() async {
    final can = await ref.read(lockProvider.notifier).canUseBiometrics;
    if (mounted) setState(() => _canBiometrics = can);
  }

  String get _title => _firstPin == null ? 'Set a PIN' : 'Confirm PIN';
  String get _subtitle => _firstPin == null
      ? 'Choose a 4-digit PIN code'
      : 'Enter the same PIN again';

  void _onDigit(String digit) {
    HapticFeedback.lightImpact();
    if (_pin.length >= 4) return;
    setState(() {
      _pin += digit;
      _error = false;
    });

    if (_pin.length == 4) {
      Future.delayed(const Duration(milliseconds: 200), _handleComplete);
    }
  }

  Future<void> _handleComplete() async {
    if (_firstPin == null) {
      // First entry — save and ask to confirm
      setState(() {
        _firstPin = _pin;
        _pin = '';
      });
    } else {
      // Confirming
      if (_pin == _firstPin) {
        await ref.read(lockProvider.notifier).setPin(_pin);
        if (_canBiometrics && mounted) {
          final useBio = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Enable biometrics?'),
              content: const Text('Use fingerprint or face to unlock the app.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('No thanks'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Enable'),
                ),
              ],
            ),
          );
          if (useBio == true) {
            await ref.read(lockProvider.notifier).setBiometrics(true);
          }
        }
        if (mounted) Navigator.pop(context);
      } else {
        HapticFeedback.heavyImpact();
        setState(() {
          _error = true;
          _pin = '';
          _firstPin = null;
        });
      }
    }
  }

  void _onDelete() {
    if (_pin.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: cs.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(_title, style: AppTextStyles.headlineMedium),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _error
                ? Text("PINs didn't match. Try again.", key: const ValueKey('err'),
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.rose))
                : Text(_subtitle, key: ValueKey(_firstPin == null ? 'first' : 'confirm'),
                    style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant)),
          ),
          const SizedBox(height: 28),

          // PIN dots
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (i) {
              final filled = i < _pin.length;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 16, height: 16,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _error
                      ? AppColors.rose
                      : filled
                          ? AppColors.lavender
                          : cs.outlineVariant,
                ),
              );
            }),
          ),
          const SizedBox(height: 32),

          // Numpad
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                for (int row = 0; row < 4; row++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        if (row < 3) ...[
                          _NumKey(label: '${row * 3 + 1}', onTap: () => _onDigit('${row * 3 + 1}')),
                          _NumKey(label: '${row * 3 + 2}', onTap: () => _onDigit('${row * 3 + 2}')),
                          _NumKey(label: '${row * 3 + 3}', onTap: () => _onDigit('${row * 3 + 3}')),
                        ] else ...[
                          const SizedBox(width: 64),
                          _NumKey(label: '0', onTap: () => _onDigit('0')),
                          _NumKey(icon: Icons.backspace_outlined, onTap: _onDelete),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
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
        width: 64, height: 64,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: icon != null
              ? Icon(icon, size: 22, color: Theme.of(context).colorScheme.onSurface)
              : Text(label!, style: AppTextStyles.headlineMedium),
        ),
      ),
    );
  }
}
