import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_tokens.dart';

/// Material theme assembled from the design tokens (see `app_tokens.dart`).
class AppTheme {
  const AppTheme._();

  // Legacy aliases kept for older widgets.
  static const Color brand = Tokens.primary;
  static const Color safe = Tokens.safe;
  static const Color caution = Tokens.caution;
  static const Color danger = Tokens.danger;
  static const Color ink = Tokens.ink;
  static const Color canvas = Tokens.page;

  static ThemeData light({String locale = 'en'}) => _build(locale);

  static ThemeData dark({String locale = 'en'}) => _build(locale);

  static ThemeData forLocale(String locale) => _build(locale);

  static ThemeData _build(String locale) {
    final family = Tokens.fontFor(locale);
    final text = Tokens.textTheme(locale);

    final scheme = const ColorScheme.light().copyWith(
      primary: Tokens.primary,
      onPrimary: Colors.white,
      secondary: Tokens.primary,
      surface: Tokens.surface,
      onSurface: Tokens.ink,
      error: Tokens.danger,
      onError: Colors.white,
      outline: Tokens.line,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: family,
      textTheme: text,
      scaffoldBackgroundColor: Tokens.page,
      canvasColor: Tokens.page,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Tokens.page,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: Tokens.ink,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: text.titleSmall?.copyWith(fontSize: 17),
      ),
      cardTheme: CardThemeData(
        color: Tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.r2xl),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Tokens.line,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Tokens.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(58),
          textStyle: text.labelLarge?.copyWith(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Tokens.r2xl),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Tokens.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(52),
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Tokens.rXl),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Tokens.primary,
          minimumSize: const Size.fromHeight(50),
          side: const BorderSide(color: Tokens.lineStrong),
          textStyle: text.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Tokens.rXl),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Tokens.primary,
          textStyle: text.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Tokens.surface,
        hintStyle: text.bodyMedium?.copyWith(color: Tokens.subtle),
        labelStyle: text.bodySmall,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Tokens.s8,
          vertical: Tokens.s7,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.rXl),
          borderSide: const BorderSide(color: Tokens.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.rXl),
          borderSide: const BorderSide(color: Tokens.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.rXl),
          borderSide: const BorderSide(color: Tokens.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Tokens.rXl),
          borderSide: const BorderSide(color: Tokens.danger),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Tokens.surface,
        selectedColor: Tokens.primaryTint,
        side: const BorderSide(color: Tokens.line),
        labelStyle: text.labelMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.rPill),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: Tokens.ink,
        contentTextStyle: text.bodySmall?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.rLg),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Tokens.surface,
        surfaceTintColor: Colors.transparent,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Tokens.primary,
        linearTrackColor: Tokens.line,
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall,
        iconColor: Tokens.muted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.rXl),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Tokens.surface,
        indicatorColor: Tokens.primaryTint,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
        height: 68,
      ),
    );
  }
}
