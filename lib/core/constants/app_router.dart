import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'app_routes.dart';
import '../../features/auth/domain/auth_provider.dart';
import '../../features/baby/domain/baby_provider.dart';
import '../../features/baby/presentation/baby_setup_screen.dart';
import '../../features/baby/presentation/baby_list_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/quick_log/presentation/quick_log_screen.dart';
import '../../features/quick_log/presentation/quick_log_sheet.dart';
import '../../features/medical/presentation/medical_screen.dart';
import '../../features/functions/presentation/functions_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/nurse/presentation/nurse_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

// Notifier that drives GoRouter.refreshListenable instead of recreating the
// router on every auth / babies state change.
class _RouterNotifier extends ChangeNotifier {
  _RouterNotifier(this._ref) {
    // Only notify when auth actually changes (UID change = sign in/out).
    // Firebase Auth fires token-refresh events that re-emit the same user —
    // ignoring those prevents spurious GoRouter rebuilds while overlays are open,
    // which would otherwise cause `_dependents.isEmpty` assertion failures.
    _ref.listen(authStateProvider, (prev, next) {
      if (prev?.valueOrNull?.uid != next.valueOrNull?.uid) notifyListeners();
    });
    _ref.listen(babiesProvider, (prev, next) {
      final prevIds = prev?.valueOrNull?.map((b) => b.id).toSet() ?? {};
      final nextIds = next.valueOrNull?.map((b) => b.id).toSet() ?? {};
      if (prevIds.length != nextIds.length) notifyListeners();
    });
  }
  final Ref _ref;

  bool get _isLoading =>
      _ref.read(authStateProvider).isLoading ||
      _ref.read(babiesProvider).isLoading;
  bool get _isLoggedIn => _ref.read(authStateProvider).valueOrNull != null;
  bool get _hasBabies =>
      (_ref.read(babiesProvider).valueOrNull ?? []).isNotEmpty;

  String? redirect(BuildContext context, GoRouterState state) {
    if (_isLoading) return null;

    final location = state.uri.path;
    final isAuthRoute =
        location == AppRoutes.login || location == AppRoutes.register;
    final isSplash = location == AppRoutes.splash;
    final isBabySetup = location == AppRoutes.babySetup;

    if (!_isLoggedIn) {
      if (isAuthRoute || isSplash) return null;
      return AppRoutes.login;
    }

    if (isSplash) {
      return _hasBabies ? AppRoutes.dashboard : AppRoutes.babySetup;
    }
    if (isAuthRoute) return AppRoutes.dashboard;
    if (!_hasBabies && !isBabySetup) return AppRoutes.babySetup;

    return null;
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterNotifier(ref);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.babySetup,
        builder: (context, state) => const BabySetupScreen(),
      ),
      GoRoute(
        path: AppRoutes.babyList,
        builder: (context, state) => const BabyListScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.dashboard,
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: AppRoutes.quickLog,
            builder: (context, state) => const QuickLogScreen(),
          ),
          GoRoute(
            path: AppRoutes.medical,
            builder: (context, state) => const MedicalScreen(),
          ),
          GoRoute(
            path: AppRoutes.nursePortal,
            builder: (context, state) => const NurseScreen(),
          ),
          GoRoute(
            path: AppRoutes.functions,
            builder: (context, state) => const FunctionsScreen(),
          ),
          GoRoute(
            path: AppRoutes.settings,
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(notifier.dispose);
  return router;
});

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: child,
      floatingActionButton: _QuickLogFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: const _BottomNav(),
    );
  }
}

class _QuickLogFab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 56,
      height: 56,
      child: FloatingActionButton(
        onPressed: () => showQuickLogSheet(context),
        elevation: 4,
        backgroundColor: AppColors.primary,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav();

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();

    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 6,
      padding: EdgeInsets.zero,
      height: 64,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(icon: FontAwesomeIcons.house, label: 'Home', route: AppRoutes.dashboard, location: location),
          _NavItem(icon: FontAwesomeIcons.heartPulse, label: 'Medical', route: AppRoutes.medical, location: location),
          const SizedBox(width: 56),
          _FunctionsNavButton(location: location),
          _NavItem(icon: FontAwesomeIcons.user, label: 'Profile', route: AppRoutes.settings, location: location),
        ],
      ),
    );
  }
}

class _FunctionsNavButton extends StatelessWidget {
  final String location;
  const _FunctionsNavButton({required this.location});

  @override
  Widget build(BuildContext context) {
    final isActive = location.startsWith(AppRoutes.functions);

    return Expanded(
      child: InkWell(
        onTap: () => context.go(AppRoutes.functions),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.primary
                      : AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: FaIcon(
                  FontAwesomeIcons.bolt,
                  color: isActive ? Colors.white : AppColors.primary,
                  size: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Functions',
                style: AppTextStyles.labelSmall.copyWith(
                  color: isActive ? AppColors.primary : AppColors.onSurfaceVariant,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String route;
  final String location;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.route,
    required this.location,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = location.startsWith(route);
    final color = isActive ? AppColors.primary : AppColors.onSurfaceVariant;

    return Expanded(
      child: InkWell(
        onTap: () => context.go(route),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FaIcon(icon, color: color, size: 18),
              const SizedBox(height: 2),
              Text(
                label,
                style: AppTextStyles.labelSmall.copyWith(
                  color: color,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
