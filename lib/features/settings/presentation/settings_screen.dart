import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_provider.dart';
import '../../auth/domain/auth_provider.dart';
import '../../app_lock/domain/lock_provider.dart';
import '../../app_lock/presentation/pin_setup_screen.dart';
import '../../../core/constants/app_admin.dart';
import '../../notifications/domain/notification_service.dart';
import '../../notifications/presentation/notification_settings_sheet.dart';
import '../../parent_sync/presentation/sync_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final themeState = ref.watch(themeModeProvider);
    final notifier = ref.read(themeModeProvider.notifier);
    final isDark = themeState.mode == ThemeMode.dark;
    final lockState = ref.watch(lockProvider);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            // Title
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 16),
              child: Text('Profile', style: AppTextStyles.headlineLarge.copyWith(color: cs.onSurface)),
            ),

            // Account card
            _AccountCard(user: user),
            const SizedBox(height: 24),

            // Settings list
            _SectionHeader('Settings'),
            const SizedBox(height: 8),
            _SettingsGroup(
              children: [
                _SettingsTile(
                  icon: isDark ? FontAwesomeIcons.moon : FontAwesomeIcons.sun,
                  iconColor: isDark ? AppColors.lavender : AppColors.honey,
                  title: isDark ? 'Dark mode' : 'Light mode',
                  subtitle: themeState.isManual ? 'Manual' : 'Auto (${ThemeModeNotifier.isNight ? "night" : "day"})',
                  trailing: Switch(
                    value: isDark,
                    activeThumbColor: AppColors.lavender,
                    onChanged: (wantDark) async {
                      if (!wantDark && ThemeModeNotifier.isNight) {
                        showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Night mode active'),
                            content: const Text(
                              'Dark mode is automatic during night hours (21:00–07:00). '
                              'You can switch to light mode after 07:00.',
                            ),
                            actions: [
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );
                        return;
                      }
                      wantDark ? await notifier.setManualDark() : await notifier.setAuto();
                    },
                  ),
                ),
                _SettingsTile(
                  icon: FontAwesomeIcons.userGroup,
                  iconColor: AppColors.mint,
                  title: 'Parent sync',
                  subtitle: 'Share data with partner',
                  onTap: () => showSyncSheet(context),
                ),
                _SettingsTile(
                  icon: FontAwesomeIcons.bell,
                  iconColor: AppColors.honey,
                  title: 'Notifications',
                  subtitle: 'Reminders & alerts',
                  onTap: () => showNotificationSettingsSheet(context),
                ),
                _SettingsTile(
                  icon: FontAwesomeIcons.lock,
                  iconColor: AppColors.lavender,
                  title: 'App lock',
                  subtitle: lockState.isEnabled
                      ? 'Enabled${lockState.biometricsEnabled ? ' · Biometrics' : ' · PIN'}'
                      : 'Off',
                  trailing: Switch(
                    value: lockState.isEnabled,
                    activeThumbColor: AppColors.lavender,
                    onChanged: (on) {
                      if (on) {
                        showPinSetupSheet(context);
                      } else {
                        ref.read(lockProvider.notifier).removePin();
                      }
                    },
                  ),
                ),
                _SettingsTile(
                  icon: FontAwesomeIcons.language,
                  iconColor: AppColors.primary,
                  title: 'Language',
                  subtitle: 'English',
                  onTap: () {},
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Danger zone
            _SectionHeader('Account'),
            const SizedBox(height: 8),
            _SettingsGroup(
              children: [
                _SettingsTile(
                  icon: FontAwesomeIcons.arrowRightFromBracket,
                  iconColor: cs.onSurfaceVariant,
                  title: 'Sign out',
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Sign out'),
                        content: const Text('Are you sure you want to sign out?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      ref.read(authServiceProvider).signOut();
                    }
                  },
                ),
                _SettingsTile(
                  icon: FontAwesomeIcons.trashCan,
                  iconColor: AppColors.rose,
                  title: 'Delete my data',
                  titleColor: AppColors.rose,
                  onTap: () {
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete all data'),
                        content: const Text(
                          'This will permanently delete your account and all associated data. '
                          'This action cannot be undone.',
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
                            onPressed: () {
                              Navigator.pop(ctx);
                              // TODO: implement account deletion
                            },
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),

            // Dev section — only visible to admin
            if (isAdmin(user?.email)) ...[
              const SizedBox(height: 24),
              _SectionHeader('Developer'),
              const SizedBox(height: 8),
              _SettingsGroup(
                children: [
                  _SettingsTile(
                    icon: FontAwesomeIcons.bug,
                    iconColor: AppColors.honey,
                    title: 'Test notification',
                    subtitle: 'Send a test push now',
                    onTap: () async {
                      final service = ref.read(notifServiceProvider);
                      await service.showNow(
                        title: 'Test notification 🔔',
                        body: 'If you see this, notifications work!',
                      );
                    },
                  ),
                  _SettingsTile(
                    icon: FontAwesomeIcons.clock,
                    iconColor: AppColors.mint,
                    title: 'Test scheduled (10 sec)',
                    subtitle: 'Feeding reminder in 10 seconds',
                    onTap: () async {
                      final service = ref.read(notifServiceProvider);
                      await service.init();
                      await service.showNow(
                        title: 'Scheduled in 10s ⏱️',
                        body: 'You will get a feeding reminder shortly.',
                      );
                      await Future.delayed(const Duration(seconds: 10));
                      await service.showNow(
                        title: 'Feeding reminder 🍼',
                        body: 'It might be time for the next feeding.',
                      );
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Account Card ─────────────────────────────────────────────────────────────

class _AccountCard extends StatelessWidget {
  final dynamic user; // Firebase User?

  const _AccountCard({required this.user});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final email = user?.email as String? ?? 'No email';
    final name = user?.displayName as String?;
    final photoUrl = user?.photoURL as String?;
    final createdAt = user?.metadata?.creationTime as DateTime?;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.lavender.withValues(alpha: 0.15),
            backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
            child: photoUrl == null
                ? Text(
                    _initials(name, email),
                    style: AppTextStyles.titleLarge.copyWith(color: AppColors.lavender),
                  )
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (name != null && name.isNotEmpty)
                  Text(name, style: AppTextStyles.titleMedium),
                Text(
                  email,
                  style: AppTextStyles.bodySmall.copyWith(color: cs.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
                if (createdAt != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Created ${DateFormat('yyyy.MM.dd').format(createdAt)}',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _initials(String? name, String email) {
    if (name != null && name.isNotEmpty) {
      final parts = name.trim().split(' ');
      if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      return name[0].toUpperCase();
    }
    return email[0].toUpperCase();
  }
}

// ── Section header ───────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 4),
        child: Text(title,
            style: AppTextStyles.labelLarge.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            )),
      );
}

// ── Settings group (card wrapper) ────────────────────────────────────────────

class _SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  const _SettingsGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              const Divider(height: 1, indent: 62, endIndent: 16),
          ],
        ],
      ),
    );
  }
}

// ── Settings tile ────────────────────────────────────────────────────────────

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.titleColor,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: FaIcon(icon, size: 15, color: iconColor),
        ),
      ),
      title: Text(
        title,
        style: AppTextStyles.titleMedium.copyWith(
          color: titleColor,
        ),
      ),
      subtitle: subtitle != null
          ? Text(subtitle!, style: AppTextStyles.bodySmall.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant))
          : null,
      trailing: trailing ?? (onTap != null
          ? FaIcon(FontAwesomeIcons.chevronRight,
              size: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)
          : null),
      onTap: onTap,
    );
  }
}
