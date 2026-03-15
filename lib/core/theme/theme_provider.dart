import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── State ─────────────────────────────────────────────────────────────────────

class ThemeModeState {
  final ThemeMode mode;
  final bool isManual;
  const ThemeModeState({required this.mode, required this.isManual});
}

// ── Provider ──────────────────────────────────────────────────────────────────

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeModeState>((ref) {
  return ThemeModeNotifier();
});

// ── Notifier ──────────────────────────────────────────────────────────────────

class ThemeModeNotifier extends StateNotifier<ThemeModeState> {
  static const _manualKey = 'theme_is_manual';

  ThemeModeNotifier()
      : super(ThemeModeState(mode: computeMode(false), isManual: false)) {
    _load();
  }

  /// 21:00 – 07:00 is considered night
  static bool get isNight {
    final h = DateTime.now().hour;
    return h >= 21 || h < 7;
  }

  /// Night always forces dark. Day: dark only if user manually chose it.
  static ThemeMode computeMode(bool isManualDark) {
    if (isNight) return ThemeMode.dark;
    return isManualDark ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final isManualDark = prefs.getBool(_manualKey) ?? false;
    state = ThemeModeState(
      mode: computeMode(isManualDark),
      isManual: isManualDark,
    );
  }

  /// User manually wants dark mode (persists through daytime).
  Future<void> setManualDark() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_manualKey, true);
    state = ThemeModeState(mode: ThemeMode.dark, isManual: true);
  }

  /// Clear manual dark — reverts to auto (light during day, dark at night).
  Future<void> setAuto() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_manualKey, false);
    state = ThemeModeState(mode: computeMode(false), isManual: false);
  }

  /// Call on app resume to re-evaluate time-based mode.
  void refreshAuto() {
    state = ThemeModeState(
      mode: computeMode(state.isManual),
      isManual: state.isManual,
    );
  }
}
