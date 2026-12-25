import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum AppThemeMode { light, dark, sepia }

enum AppFontPair {
  tajawalInter,
  ibmPlex;

  String get labelAr =>
      this == AppFontPair.tajawalInter ? 'Tajawal + Inter' : 'IBM Plex Arabic + Sans';

  String get labelEn =>
      this == AppFontPair.tajawalInter ? 'Tajawal + Inter' : 'IBM Plex Arabic + Sans';
}

class AppTheme {
  // Calm purple / lavender accents
  static const Color primaryPurple = Color(0xFF7C3AED);
  static const Color secondaryLavender = Color(0xFF8B5CF6);
  static const Color darkLavender = Color(0xFFA78BFA);

  static ThemeData buildTheme({
    required AppThemeMode mode,
    required AppFontPair fontPair,
    required bool isArabic,
  }) {
    final isDark = mode == AppThemeMode.dark;
    final isSepia = mode == AppThemeMode.sepia;

    final Color scaffoldBg = isDark
        ? const Color(0xFF110F18)
        : isSepia
            ? const Color(0xFFF6EFE2)
            : const Color(0xFFFAF8FC);

    final Color cardBg = isDark
        ? const Color(0xFF1A1724)
        : isSepia
            ? const Color(0xFFFDF8EE)
            : Colors.white;

    final Color surfaceAlt = isDark
        ? const Color(0xFF262134)
        : isSepia
            ? const Color(0xFFEFE4D0)
            : const Color(0xFFF2EDF9);

    final Color accent = isDark ? darkLavender : primaryPurple;

    final Color onSurface = isDark
        ? const Color(0xFFF3EFFA)
        : isSepia
            ? const Color(0xFF2C2218)
            : const Color(0xFF1C1726);

    final Color mutedText = isDark
        ? const Color(0xFFA99FC0)
        : isSepia
            ? const Color(0xFF6B5946)
            : const Color(0xFF625972);

    final Color outlineColor = isDark
        ? const Color(0xFF342D46)
        : isSepia
            ? const Color(0xFFDCCDB4)
            : const Color(0xFFE5DCF2);

    final colorScheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: accent,
      onPrimary: isDark ? const Color(0xFF1A0E33) : Colors.white,
      secondary: secondaryLavender,
      onSecondary: Colors.white,
      error: isDark ? const Color(0xFFF28B82) : const Color(0xFFC62828),
      onError: Colors.white,
      surface: cardBg,
      onSurface: onSurface,
      surfaceContainerHighest: surfaceAlt,
      onSurfaceVariant: mutedText,
      outline: outlineColor,
    );

    final baseTextTheme = isDark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;

    final String? fontFamily = fontPair == AppFontPair.tajawalInter
        ? (isArabic
            ? GoogleFonts.tajawal().fontFamily
            : GoogleFonts.inter().fontFamily)
        : (isArabic
            ? GoogleFonts.ibmPlexSansArabic().fontFamily
            : GoogleFonts.ibmPlexSans().fontFamily);

    final textTheme = baseTextTheme.apply(fontFamily: fontFamily);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      fontFamily: fontFamily,
      textTheme: textTheme.apply(
        bodyColor: onSurface,
        displayColor: onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: cardBg,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: outlineColor.withValues(alpha: 0.7)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        indicatorColor: accent.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : mutedText,
          );
        }),
      ),
    );
  }
}
