import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/baby_profile.dart';
import '../domain/baby_provider.dart';
import '../../quick_log/domain/log_provider.dart';

class BabyListScreen extends ConsumerWidget {
  const BabyListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final babies = ref.watch(babiesProvider).valueOrNull ?? [];
    final activeBabyId = ref.watch(activeBabyIdProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Babies'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push(AppRoutes.babySetup),
            icon: const FaIcon(FontAwesomeIcons.plus, size: 14),
            label: const Text('Add'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: babies.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final baby = babies[i];
          final isActive = baby.id == activeBabyId;
          return _BabyTile(
            baby: baby,
            isActive: isActive,
            onTap: () async {
              await ref.read(activeBabyIdProvider.notifier).setActive(baby.id);
              if (context.mounted) context.go(AppRoutes.dashboard);
            },
          );
        },
      ),
    );
  }
}

class _BabyTile extends ConsumerWidget {
  final BabyProfile baby;
  final bool isActive;
  final VoidCallback onTap;

  const _BabyTile({required this.baby, required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = baby.gender == BabyGender.boy ? AppColors.lavender
        : baby.gender == BabyGender.girl ? AppColors.rose
        : AppColors.mint;
    final sleepStart = ref.watch(babySleepStatusProvider(baby.id)).valueOrNull;
    final isSleeping = sleepStart != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSleeping
              ? const Color(0xFF1A1A3E)
              : isActive ? color.withValues(alpha: 0.08) : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSleeping
                ? const Color(0xFF9B8FE8)
                : isActive ? color : color.withValues(alpha: 0.2),
            width: isSleeping || isActive ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Stack(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isSleeping
                        ? const Color(0xFF9B8FE8).withValues(alpha: 0.15)
                        : color.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      isSleeping ? '🌙'
                          : baby.gender == BabyGender.boy ? '👦'
                          : baby.gender == BabyGender.girl ? '👧'
                          : '🌟',
                      style: const TextStyle(fontSize: 28),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    baby.name,
                    style: AppTextStyles.titleLarge.copyWith(
                      color: isSleeping ? Colors.white : null,
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (isSleeping)
                    Text(
                      'Sleeping since ${_timeStr(sleepStart)}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: const Color(0xFF9B8FE8),
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else ...[
                    Text(_ageText(baby.birthDate),
                      style: AppTextStyles.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 3),
                    Text(_birthDateText(baby.birthDate),
                      style: AppTextStyles.labelSmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ],
                ],
              ),
            ),
            if (isSleeping)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF9B8FE8).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('💤 Sleeping', style: AppTextStyles.labelSmall.copyWith(
                  color: const Color(0xFF9B8FE8),
                  fontWeight: FontWeight.w700,
                )),
              )
            else if (isActive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('Active', style: AppTextStyles.labelSmall.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                )),
              )
            else
              FaIcon(FontAwesomeIcons.chevronRight, size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  String _timeStr(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _ageText(DateTime birthDate) {
    final days = DateTime.now().difference(birthDate).inDays;
    if (days < 7) return '$days days old';
    if (days < 30) return '${days ~/ 7} weeks old';
    final months = (days / 30.44).floor();
    if (months < 24) return '$months months old';
    return '${months ~/ 12} years old';
  }

  String _birthDateText(DateTime d) =>
      '${d.year}. ${d.month.toString().padLeft(2, '0')}. ${d.day.toString().padLeft(2, '0')}.';
}
