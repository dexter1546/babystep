import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand pasztell paletta
  static const Color lavender = Color(0xFF7B8CDE);   // Levendula
  static const Color rose = Color(0xFFF4A7BB);        // Rózsa
  static const Color mint = Color(0xFF7BC8A4);        // Menta
  static const Color honey = Color(0xFFF2C57C);       // Méz

  // Light theme
  static const Color background = Color(0xFFFBF8FF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF5F0FF);
  static const Color onBackground = Color(0xFF1A1A2E);
  static const Color onSurface = Color(0xFF2D2D44);
  static const Color onSurfaceVariant = Color(0xFF6B6B8A);

  static const Color primary = lavender;
  static const Color primaryLight = Color(0xFFB8C1F0);
  static const Color primaryDark = Color(0xFF5A6BC4);
  static const Color onPrimary = Color(0xFFFFFFFF);

  static const Color secondary = rose;
  static const Color onSecondary = Color(0xFF5C2A38);

  static const Color tertiary = mint;
  static const Color onTertiary = Color(0xFF1A4A38);

  static const Color accent = honey;
  static const Color onAccent = Color(0xFF5C3D00);

  // Semantic
  static const Color error = Color(0xFFE53E3E);
  static const Color warning = Color(0xFFED8936);
  static const Color success = Color(0xFF48BB78);
  static const Color info = lavender;

  // Alert severity (védőnői modul)
  static const Color alertRed = Color(0xFFE53E3E);
  static const Color alertYellow = Color(0xFFECC94B);
  static const Color alertBlue = Color(0xFF4299E1);

  // Dark theme
  static const Color darkBackground = Color(0xFF0F0F1A);
  static const Color darkSurface = Color(0xFF1A1A2E);
  static const Color darkSurfaceVariant = Color(0xFF252540);
  static const Color darkOnBackground = Color(0xFFF0EDFF);
  static const Color darkOnSurface = Color(0xFFE0DBFF);
  static const Color darkOnSurfaceVariant = Color(0xFFA0A0C0);

  // Dark mode éjjeli extra dim (2700K vöröses tónus)
  static const Color nightDimOverlay = Color(0x33FF6B00);
}
