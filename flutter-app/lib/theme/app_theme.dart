import 'package:flutter/material.dart';

class AppColors {
  static const navyBg = Color(0xFF070D19);
  static const navySurface = Color(0xFF0F1A2E);
  static const navySurface2 = Color(0xFF162440);
  static const navyBorder = Color(0xFF1F3257);

  static const accentBlue = Color(0xFF2563EB);
  static const accentCyan = Color(0xFF38BDF8);
  static const accentBlueContainer = Color(0xFF162D5A);

  static const textPrimary = Color(0xFFF1F5F9);
  static const textSecondary = Color(0xFF94A3B8);
  static const textMuted = Color(0xFF64748B);

  static const online = Color(0xFF10B981);
  static const offline = Color(0xFFEF4444);
  static const pending = Color(0xFFF59E0B);
}

ThemeData buildHiSmartHomeTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.navyBg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.accentBlue,
      secondary: AppColors.accentCyan,
      surface: AppColors.navySurface,
      error: AppColors.offline,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navyBg,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.navyBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.navyBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.navyBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.accentCyan),
      ),
    ),
  );
}
