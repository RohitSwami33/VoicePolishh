import 'package:flutter/material.dart';

class AppColors {
  // Light theme
  static const background = lightBackground;
  static const lightBackground = Color(0xFFF2F2F2);
  static const cardWhite = Color(0xFFFFFFFF);
  static const lightTextPrimary = Color(0xFF1A1A1A);
  static const lightTextSecondary = Color(0xFF666666);
  static const lightTextMuted = Color(0xFF999999);
  static const lightNavSelected = Color(0xFF1A1A1A);
  static const lightNavUnselected = Color(0xFF999999);

  // Dark theme
  static const darkBackground = Color(0xFF121212);
  static const darkCard = Color(0xFF1E1E1E);
  static const darkTextPrimary = Color(0xFFEAEAEA);
  static const darkTextSecondary = Color(0xFFAAAAAA);
  static const darkTextMuted = Color(0xFF666666);
  static const darkNavSelected = Color(0xFFEAEAEA);
  static const darkNavUnselected = Color(0xFF666666);

  // Shared
  static const brandGreen = Color(0xFF1B5E4B);

  // Aliases for backward compatibility
  static const textPrimary = lightTextPrimary;
  static const textSecondary = lightTextSecondary;
  static const textMuted = lightTextMuted;
}

class AppColorsTheme {
  final Color background;
  final Color card;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color navSelected;
  final Color navUnselected;

  const AppColorsTheme({
    required this.background,
    required this.card,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.navSelected,
    required this.navUnselected,
  });

  static const light = AppColorsTheme(
    background: AppColors.lightBackground,
    card: AppColors.cardWhite,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: AppColors.lightTextMuted,
    navSelected: AppColors.lightNavSelected,
    navUnselected: AppColors.lightNavUnselected,
  );

  static const dark = AppColorsTheme(
    background: AppColors.darkBackground,
    card: AppColors.darkCard,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    navSelected: AppColors.darkNavSelected,
    navUnselected: AppColors.darkNavUnselected,
  );
}

TextStyle headlineMedium = TextStyle(
  fontSize: 32,
  fontWeight: FontWeight.w700,
  color: AppColors.lightTextPrimary,
);

class AppTheme {
  static ThemeData get light => ThemeData(
    scaffoldBackgroundColor: AppColorsTheme.light.background,
    colorScheme: ColorScheme.light(
      primary: AppColors.brandGreen,
      surface: AppColorsTheme.light.card,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColorsTheme.light.background,
      elevation: 0,
      iconTheme: IconThemeData(color: AppColorsTheme.light.textPrimary),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColorsTheme.light.background,
      elevation: 0,
      selectedItemColor: AppColorsTheme.light.navSelected,
      unselectedItemColor: AppColorsTheme.light.navUnselected,
    ),
    useMaterial3: true,
  );

  static ThemeData get dark => ThemeData(
    scaffoldBackgroundColor: AppColorsTheme.dark.background,
    colorScheme: ColorScheme.dark(
      primary: AppColors.brandGreen,
      surface: AppColorsTheme.dark.card,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColorsTheme.dark.background,
      elevation: 0,
      iconTheme: IconThemeData(color: AppColorsTheme.dark.textPrimary),
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColorsTheme.dark.background,
      elevation: 0,
      selectedItemColor: AppColorsTheme.dark.navSelected,
      unselectedItemColor: AppColorsTheme.dark.navUnselected,
    ),
    useMaterial3: true,
  );
}
