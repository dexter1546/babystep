import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── State ────────────────────────────────────────────────────────────────────

class AppLockState {
  final bool loaded; // true after SharedPreferences read
  final bool isEnabled;
  final bool biometricsEnabled;
  final bool isLocked;

  const AppLockState({
    this.loaded = false,
    this.isEnabled = false,
    this.biometricsEnabled = false,
    this.isLocked = false,
  });

  AppLockState copyWith({bool? loaded, bool? isEnabled, bool? biometricsEnabled, bool? isLocked}) =>
      AppLockState(
        loaded: loaded ?? this.loaded,
        isEnabled: isEnabled ?? this.isEnabled,
        biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
        isLocked: isLocked ?? this.isLocked,
      );
}

// ── Provider ─────────────────────────────────────────────────────────────────

final lockProvider = StateNotifierProvider<LockNotifier, AppLockState>((ref) {
  return LockNotifier();
});

// ── Notifier ─────────────────────────────────────────────────────────────────

class LockNotifier extends StateNotifier<AppLockState> {
  static const _pinKey = 'app_lock_pin_hash';
  static const _bioKey = 'app_lock_biometrics';
  final _localAuth = LocalAuthentication();

  LockNotifier() : super(const AppLockState()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final hasPin = prefs.getString(_pinKey) != null;
    final bio = prefs.getBool(_bioKey) ?? false;
    state = AppLockState(
      loaded: true,
      isEnabled: hasPin,
      biometricsEnabled: bio,
      isLocked: hasPin, // locked on startup if PIN is set
    );
  }

  String _hash(String pin) => sha256.convert(utf8.encode(pin)).toString();

  Future<bool> setPin(String pin) async {
    if (pin.length < 4) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey, _hash(pin));
    state = state.copyWith(isEnabled: true, isLocked: false);
    return true;
  }

  Future<void> removePin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pinKey);
    await prefs.remove(_bioKey);
    state = const AppLockState();
  }

  Future<bool> verifyPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_pinKey);
    if (stored == null) return false;
    if (_hash(pin) == stored) {
      state = state.copyWith(isLocked: false);
      return true;
    }
    return false;
  }

  Future<void> setBiometrics(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bioKey, enabled);
    state = state.copyWith(biometricsEnabled: enabled);
  }

  Future<bool> get canUseBiometrics async {
    try {
      final available = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      return available && isDeviceSupported;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    try {
      final success = await _localAuth.authenticate(
        localizedReason: 'Unlock BabyStep',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
      if (success) {
        state = state.copyWith(isLocked: false);
      }
      return success;
    } catch (_) {
      return false;
    }
  }

  void lock() {
    if (state.isEnabled) {
      state = state.copyWith(isLocked: true);
    }
  }
}
