import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/app_lock/domain/lock_provider.dart';
import 'features/app_lock/presentation/lock_screen.dart';

final firebaseInitializedProvider = Provider<bool>((ref) => false);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  bool firebaseOk = false;
  try {
    await Firebase.initializeApp();
    firebaseOk = true;
  } catch (_) {
    // Firebase not yet configured — app runs without auth
  }

  runApp(
    ProviderScope(
      overrides: [
        firebaseInitializedProvider.overrideWithValue(firebaseOk),
      ],
      child: const BabyStepApp(),
    ),
  );
}

class BabyStepApp extends ConsumerWidget {
  const BabyStepApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'BabyStep',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider).mode,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('hu', 'HU'),
        Locale('en', 'US'),
      ],
      locale: const Locale('hu', 'HU'),
      builder: (context, child) => _AppLockWrapper(child: child!),
    );
  }
}

/// Overlays the lock screen when the app is locked.
/// Also locks the app when it goes to background and comes back.
class _AppLockWrapper extends ConsumerStatefulWidget {
  final Widget child;
  const _AppLockWrapper({required this.child});

  @override
  ConsumerState<_AppLockWrapper> createState() => _AppLockWrapperState();
}

class _AppLockWrapperState extends ConsumerState<_AppLockWrapper>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      ref.read(lockProvider.notifier).lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(lockProvider);

    final showSetup = lockState.loaded && !lockState.isEnabled;

    return Stack(
      children: [
        widget.child,
        if (lockState.isLocked)
          const Positioned.fill(child: LockScreen()),
        if (showSetup)
          Positioned.fill(child: _FullScreenPinSetup(onDone: () => setState(() {}))),
      ],
    );
  }
}

/// Full-screen PIN setup rendered directly in the Stack (no Navigator needed).
class _FullScreenPinSetup extends ConsumerStatefulWidget {
  final VoidCallback onDone;
  const _FullScreenPinSetup({required this.onDone});

  @override
  ConsumerState<_FullScreenPinSetup> createState() => _FullScreenPinSetupState();
}

class _FullScreenPinSetupState extends ConsumerState<_FullScreenPinSetup> {
  String _pin = '';
  String? _firstPin;
  bool _error = false;

  String get _title => _firstPin == null ? 'Set a PIN' : 'Confirm PIN';
  String get _subtitle => _firstPin == null
      ? 'Choose a 4-digit PIN to protect your data'
      : 'Enter the same PIN again';

  void _onDigit(String digit) {
    if (_pin.length >= 4) return;
    setState(() { _pin += digit; _error = false; });
    if (_pin.length == 4) {
      Future.delayed(const Duration(milliseconds: 200), _handleComplete);
    }
  }

  Future<void> _handleComplete() async {
    if (_firstPin == null) {
      setState(() { _firstPin = _pin; _pin = ''; });
    } else {
      if (_pin == _firstPin) {
        final notifier = ref.read(lockProvider.notifier);
        await notifier.setPin(_pin);
        // Enable biometrics automatically if available
        final canBio = await notifier.canUseBiometrics;
        if (canBio) await notifier.setBiometrics(true);
        if (mounted) widget.onDone();
      } else {
        setState(() { _error = true; _pin = ''; _firstPin = null; });
      }
    }
  }

  void _onDelete() {
    if (_pin.isEmpty) return;
    setState(() { _pin = _pin.substring(0, _pin.length - 1); _error = false; });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),
            const Text('🔒', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 20),
            Text(_title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _error
                  ? Text("PINs didn't match. Try again.",
                      key: const ValueKey('err'),
                      style: TextStyle(color: Colors.red.shade400, fontSize: 14))
                  : Text(_subtitle,
                      key: ValueKey(_firstPin == null ? 'a' : 'b'),
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14)),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 16, height: 16,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _error ? Colors.red.shade400 : i < _pin.length ? cs.primary : cs.outlineVariant,
                ),
              )),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: Column(
                children: [
                  for (int row = 0; row < 4; row++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: row < 3
                            ? List.generate(3, (c) {
                                final d = '${row * 3 + c + 1}';
                                return _nk(d, () => _onDigit(d), cs);
                              })
                            : [
                                const SizedBox(width: 64),
                                _nk('0', () => _onDigit('0'), cs),
                                _nk(null, _onDelete, cs, icon: Icons.backspace_outlined),
                              ],
                      ),
                    ),
                ],
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _nk(String? label, VoidCallback onTap, ColorScheme cs, {IconData? icon}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 64, height: 64,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: icon != null
              ? Icon(icon, size: 22, color: cs.onSurface)
              : Text(label!, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}
