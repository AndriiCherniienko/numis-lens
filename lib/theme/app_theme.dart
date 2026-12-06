import 'package:flutter/material.dart';

class AppColors {
  static const ink = Color(0xFF101828);
  static const parchment = Color(0xFFF7F3EA);
  static const sand = Color(0xFFE8DFCF);
  static const bronze = Color(0xFFB07A3A);
  static const bronzeDark = Color(0xFF8A5A24);
  static const patina = Color(0xFF2F6F62);
  static const alert = Color(0xFFB54708);
  static const muted = Color(0xFF667085);
  static const surface = Color(0xFFFFFFFF);
  static const darkBg = Color(0xFF0C1117);
  static const darkSurface = Color(0xFF151C24);
  static const darkText = Color(0xFFF3EDE0);
  static const darkMuted = Color(0xFF98A2B3);
}

class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.bronze,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.bronze,
      onPrimary: Colors.white,
      secondary: AppColors.patina,
      onSecondary: Colors.white,
      surface: AppColors.parchment,
      onSurface: AppColors.ink,
      error: AppColors.alert,
    );

    return _base(
      scheme: scheme,
      background: AppColors.parchment,
      surface: AppColors.surface,
      text: AppColors.ink,
      muted: AppColors.muted,
      border: AppColors.sand,
    );
  }

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.bronze,
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFFD2A46A),
      onPrimary: AppColors.ink,
      secondary: const Color(0xFF7FB8A8),
      onSecondary: AppColors.ink,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkText,
      error: const Color(0xFFF79009),
    );

    return _base(
      scheme: scheme,
      background: AppColors.darkBg,
      surface: AppColors.darkSurface,
      text: AppColors.darkText,
      muted: AppColors.darkMuted,
      border: const Color(0xFF2A3441),
    );
  }

  static ThemeData _base({
    required ColorScheme scheme,
    required Color background,
    required Color surface,
    required Color text,
    required Color muted,
    required Color border,
  }) {
    final textTheme = ThemeData(brightness: scheme.brightness)
        .textTheme
        .apply(bodyColor: text, displayColor: text)
        .copyWith(
          displaySmall: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
            color: text,
          ),
          headlineSmall: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: text,
          ),
          titleLarge: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: text,
          ),
          titleMedium: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: text,
          ),
          bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: text),
          bodySmall: TextStyle(fontSize: 12, height: 1.4, color: muted),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: text,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.bronze, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: AppColors.bronze.withValues(alpha: 0.16),
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: text),
        ),
      ),
      dividerColor: border,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
