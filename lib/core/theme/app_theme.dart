import 'package:flutter/material.dart';

/// সবুজ-ক্রিম প্যালেট (ব্যবহারকারীর সিদ্ধান্ত, ২০২৬-১২-২৬)।
/// প্রধান #146B3A, ক্রিম পটভূমি #FAF7F0।
abstract final class AppColors {
  static const primary = Color(0xFF146B3A);
  static const primaryDark = Color(0xFF4CC38A);
  static const primaryContainer = Color(0xFFDDF0E2);
  static const primaryContainerDark = Color(0xFF173D27);
  static const accent = Color(0xFFE8A13A);
  static const background = Color(0xFFFAF7F0);
  static const backgroundDark = Color(0xFF101613);
  static const surface = Colors.white;
  static const surfaceDark = Color(0xFF1A211D);
  static const income = Color(0xFF146B3A);
  static const expense = Color(0xFFC0392B);
  static const expenseDark = Color(0xFFFF8A7A);
  static const warning = Color(0xFFB7791F);
  static const warningDark = Color(0xFFF2C14E);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: brightness,
  ).copyWith(
    primary: dark ? AppColors.primaryDark : AppColors.primary,
    primaryContainer:
        dark ? AppColors.primaryContainerDark : AppColors.primaryContainer,
    secondary: AppColors.accent,
    surface: dark ? AppColors.surfaceDark : AppColors.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor:
        dark ? AppColors.backgroundDark : AppColors.background,
    // ফন্ট ফাইল assets/fonts/-এ রাখলে নিচের লাইন চালু করুন (assets/fonts/README.md):
    // fontFamily: 'HindSiliguri',
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
    ),
  );
}
