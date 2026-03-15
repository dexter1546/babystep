import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bottom_sheet_handle.dart';
import '../domain/log_provider.dart';

void showDiaperBottomSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _DiaperSheet(),
  );
}

class _DiaperSheet extends ConsumerStatefulWidget {
  const _DiaperSheet();

  @override
  ConsumerState<_DiaperSheet> createState() => _DiaperSheetState();
}

class _DiaperSheetState extends ConsumerState<_DiaperSheet> {
  bool _saved = false;

  void _save() async {
    HapticFeedback.mediumImpact();
    setState(() => _saved = true);
    try {
      await ref.read(logServiceProvider).logDiaper();
    } catch (_) {}
    await Future.delayed(const Duration(milliseconds: 900));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BottomSheetHandle(title: 'Diaper Change'),
          const SizedBox(height: 16),
          Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, MediaQuery.of(context).viewInsets.bottom + 40),
            child: Column(
              children: [
                Text('Tap to log', style: AppTextStyles.bodyMedium.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: _saved ? null : _save,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutBack,
                    width: double.infinity,
                    height: 80,
                    decoration: BoxDecoration(
                      color: _saved ? AppColors.mint : AppColors.mint.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.mint, width: _saved ? 0 : 2),
                    ),
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: _saved
                            ? Row(
                                key: const ValueKey('done'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const FaIcon(FontAwesomeIcons.check, color: Colors.white, size: 22),
                                  const SizedBox(width: 10),
                                  Text('Logged!', style: AppTextStyles.titleLarge.copyWith(color: Colors.white)),
                                ],
                              )
                            : Row(
                                key: const ValueKey('btn'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('🧷', style: TextStyle(fontSize: 28)),
                                  const SizedBox(width: 10),
                                  Text('Diaper changed ✓', style: AppTextStyles.titleLarge.copyWith(color: AppColors.mint)),
                                ],
                              ),
                      ),
                    ),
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
