import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum CockpitAccent {
  geoPurple,
  electricCyan,
  racingAmber,
  emeraldEco,
}

extension CockpitAccentExt on CockpitAccent {
  Color get primary {
    switch (this) {
      case CockpitAccent.geoPurple:
        return const Color(0xFF7C5CFF);
      case CockpitAccent.electricCyan:
        return const Color(0xFF00E5FF);
      case CockpitAccent.racingAmber:
        return const Color(0xFFFF9F0A);
      case CockpitAccent.emeraldEco:
        return const Color(0xFF10B981);
    }
  }

  Color get secondary {
    switch (this) {
      case CockpitAccent.geoPurple:
        return const Color(0xFFB29DFF);
      case CockpitAccent.electricCyan:
        return const Color(0xFF3B82F6);
      case CockpitAccent.racingAmber:
        return const Color(0xFFFF5E3A);
      case CockpitAccent.emeraldEco:
        return const Color(0xFF06B6D4);
    }
  }

  String label(bool isKa) {
    switch (this) {
      case CockpitAccent.geoPurple:
        return isKa ? 'GeoOBD იისფერი' : 'GeoOBD Purple';
      case CockpitAccent.electricCyan:
        return isKa ? 'ელექტრო ციანი' : 'Electric Cyan';
      case CockpitAccent.racingAmber:
        return isKa ? 'სპორტული ქარვა' : 'Sport Amber';
      case CockpitAccent.emeraldEco:
        return isKa ? 'ზურმუხტი' : 'Emerald Eco';
    }
  }
}

class AppColors {
  // GeoOBD Deep Obsidian-Violet Palette
  static const Color bgObsidian = Color(0xFF0E0D15);
  static const Color bgSurface = Color(0xFF141320);
  static const Color bgCard = Color(0xFF181726);
  static const Color bgCardElevated = Color(0xFF201E32);
  static const Color borderSubtle = Color(0xFF292640);
  static const Color borderBright = Color(0xFF3D3860);

  static const Color textPrimary = Color(0xFFF5F5FA);
  static const Color textSecondary = Color(0xFF9E9BB8);
  static const Color textMuted = Color(0xFF6B6785);

  static const Color statusOk = Color(0xFF1EB980);
  static const Color statusWarn = Color(0xFFF59E0B);
  static const Color statusError = Color(0xFFEF4444);
  static const Color statusInfo = Color(0xFF38BDF8);
}

class AppTheme {
  static ThemeData build(CockpitAccent accent) {
    final colorScheme = ColorScheme.dark(
      primary: accent.primary,
      secondary: accent.secondary,
      surface: AppColors.bgSurface,
      error: AppColors.statusError,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: AppColors.textPrimary,
    );

    final baseText = GoogleFonts.notoSansGeorgianTextTheme(
      ThemeData.dark().textTheme,
    ).apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.bgObsidian,
      textTheme: baseText,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.borderSubtle, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderSubtle,
        thickness: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.bgSurface,
        indicatorColor: accent.primary.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent.primary : AppColors.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? accent.primary : AppColors.textMuted,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.bgCardElevated,
        contentTextStyle: const TextStyle(color: AppColors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.borderBright),
        ),
      ),
    );
  }
}
