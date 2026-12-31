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
            : const Color(0xFFFAF9FC);

    final Color cardBg = isDark
        ? const Color(0xFF191622)
        : isSepia
            ? const Color(0xFFFCF7EC)
            : Colors.white;

    final Color surfaceAlt = isDark
        ? const Color(0xFF231F30)
        : isSepia
            ? const Color(0xFFEFE4D0)
            : const Color(0xFFF3F0F8);

    final Color accent = isDark ? darkLavender : primaryPurple;

    final Color onSurface = isDark
        ? const Color(0xFFF2EEF9)
        : isSepia
            ? const Color(0xFF2A2118)
            : const Color(0xFF1A1625);

    final Color mutedText = isDark
        ? const Color(0xFFA49BB8)
        : isSepia
            ? const Color(0xFF6B5A48)
            : const Color(0xFF665E75);

    final Color outlineColor = isDark
        ? const Color(0xFF2E283E)
        : isSepia
            ? const Color(0xFFDDD0B8)
            : const Color(0xFFE7E2F0);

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

    final baseTextTheme =
        isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;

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
        backgroundColor: Color.alphaBlend(
          accent.withValues(alpha: 0.03),
          cardBg,
        ),
        foregroundColor: onSurface,
        elevation: 2,
        scrolledUnderElevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(color: outlineColor.withValues(alpha: 0.7), width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 2,
          shadowColor: accent.withValues(alpha: 0.3),
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: outlineColor, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: outlineColor,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: outlineColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: outlineColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Color.alphaBlend(
          accent.withValues(alpha: 0.03),
          cardBg,
        ),
        height: 64,
        elevation: 0,
        indicatorColor: accent.withValues(alpha: 0.12),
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
