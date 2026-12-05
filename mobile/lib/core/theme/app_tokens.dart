import 'package:flutter/material.dart';

/// Design tokens taken from the HTML design sources in `screens/` (`design/*.html`).
///
/// Every colour, radius and size here appears verbatim in the mockups, so screens can be
/// ported 1:1 instead of being "inspired by" them.
class Tokens {
  const Tokens._();

  // ---- surfaces -------------------------------------------------------------------
  static const Color page = Color(0xFFFAF9F5); // app background
  static const Color mapBg = Color(0xFFEEF1F5); // map canvas
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFF7F9FC);
  static const Color line = Color(0xFFE6EAF0);
  static const Color lineStrong = Color(0xFFD5DBE5);

  // ---- ink -----------------------------------------------------------------------
  static const Color ink = Color(0xFF0F1B2D); // headings
  static const Color body = Color(0xFF3D4A5C); // body copy
  static const Color muted = Color(0xFF5B6779); // secondary
  static const Color subtle = Color(0xFF8A94A6); // captions

  // ---- brand ---------------------------------------------------------------------
  static const Color primary = Color(0xFF2B59D9);
  static const Color primaryDark = Color(0xFF1E44B0);
  static const Color primaryTint = Color(0xFFF1F5FF);
  static const Color primaryTint2 = Color(0xFFEEF3FF);
  static const Color primaryTint3 = Color(0xFFEAF0FE);

  // ---- risk bands ----------------------------------------------------------------
  static const Color safe = Color(0xFF30A46C);
  static const Color safeInk = Color(0xFF18794E);
  static const Color safeTint = Color(0xFFE9F7EF);

  static const Color caution = Color(0xFFF5A524);
  static const Color cautionInk = Color(0xFF9A6200);
  static const Color cautionTint = Color(0xFFFFF3DC);

  static const Color danger = Color(0xFFE5484D);
  static const Color dangerInk = Color(0xFFC62A2F);
  static const Color dangerTint = Color(0xFFFDE8E8);
  static const Color dangerDeep = Color(0xFF5C2B2E);
  static const Color dangerDarkBg = Color(0xFF2A1215);
  static const Color dangerSoft = Color(0xFFFF8A80);

  // ---- extended palette (every remaining hex used anywhere in the mockups) --------
  static const Color fillQuiet = Color(0xFFF4F6FA); // quiet square buttons
  static const Color fillTint = Color(0xFFEBEFF5);
  static const Color navy = Color(0xFF1E3A8A); // deep blue on light fills
  static const Color slateBlue = Color(0xFF3D4A7A);
  static const Color primaryMid = Color(0xFF5B84F0);
  static const Color primaryLight = Color(0xFF9DB5F2);
  static const Color primaryLighter = Color(0xFFC9D6F7);

  static const Color safeDeep = Color(0xFF2A5B43);
  static const Color safeLight = Color(0xFF4CBF86);

  static const Color cautionDeep = Color(0xFF6B4A0A);
  static const Color cautionDeep2 = Color(0xFF5C4200);
  static const Color cautionInk2 = Color(0xFF7A5200);
  static const Color cautionTint2 = Color(0xFFFFF8EC);
  static const Color cautionTint3 = Color(0xFFFFF6E6);
  static const Color cautionTint4 = Color(0xFFFFE7B8);
  static const Color cautionLine = Color(0xFFF6E2BD);
  static const Color cautionLine2 = Color(0xFFF0DDB8);
  static const Color cautionLine3 = Color(0xFFF0E3C8);

  static const Color dangerLine = Color(0xFFF6C9CA);

  static const Color lineSoft = Color(0xFFF0F2F5);
  static const Color lineMid = Color(0xFFE1E6EE);
  static const Color lineCool = Color(0xFFC9D2DE);
  static const Color lineBlue = Color(0xFFDDE2EA);

  // ---- map -----------------------------------------------------------------------
  static const Color park = Color(0xFFDCEFD8);
  static const Color water = Color(0xFFD4E6F6);
  static const Color roadCasing = Color(0xFFDDE2E8);
  static const Color roadFill = Color(0xFFFFFFFF);
  static const Color roadMajorCasing = Color(0xFFF2CF74);
  static const Color roadMajorFill = Color(0xFFFDE9A9);

  /// Band colour, ink and tint for a semantic band ('safe' | 'caution' | 'danger').
  static Color bandColor(String band) => switch (band) {
        'danger' => danger,
        'caution' => caution,
        _ => safe,
      };

  static Color bandInk(String band) => switch (band) {
        'danger' => dangerInk,
        'caution' => cautionInk,
        _ => safeInk,
      };

  static Color bandTint(String band) => switch (band) {
        'danger' => dangerTint,
        'caution' => cautionTint,
        _ => safeTint,
      };

  // ---- radii ---------------------------------------------------------------------
  static const double r3 = 3;
  static const double rXs = 6;
  static const double r7 = 7;
  static const double rSm = 8;
  static const double r9 = 9;
  static const double rMd = 11;
  static const double r12 = 12;
  static const double r13 = 13;
  static const double rLg = 14;
  static const double r15 = 15;
  static const double rXl = 16;
  static const double r2xl = 18;
  static const double r3xl = 20;
  static const double r4xl = 22;
  static const double r24 = 24;
  static const double r26 = 26;
  static const double rSheet = 28;
  static const double r30 = 30;
  static const double r32 = 32;
  static const double rPill = 999;
  static const double r99 = 99;

  // ---- spacing -------------------------------------------------------------------
  static const double s1 = 2;
  static const double s2 = 4;
  static const double s3 = 6;
  static const double s4 = 8;
  static const double s5 = 10;
  static const double s6 = 12;
  static const double s7 = 14;
  static const double s8 = 16;
  static const double s9 = 18;
  static const double s10 = 20;
  static const double s12 = 24;
  static const double s14 = 28;

  // ---- elevation -----------------------------------------------------------------
  static const List<BoxShadow> shadowSoft = [
    BoxShadow(color: Color(0x1A102040), blurRadius: 4, offset: Offset(0, 1)),
  ];
  static const List<BoxShadow> shadowChip = [
    BoxShadow(color: Color(0x1A102040), blurRadius: 14, offset: Offset(0, 4)),
  ];
  static const List<BoxShadow> shadowFloat = [
    BoxShadow(color: Color(0x1F102040), blurRadius: 24, offset: Offset(0, 8)),
  ];
  static const List<BoxShadow> shadowSheet = [
    BoxShadow(color: Color(0x24102040), blurRadius: 36, offset: Offset(0, 12)),
  ];
  static const List<BoxShadow> shadowDanger = [
    BoxShadow(color: Color(0x59E5484D), blurRadius: 12, offset: Offset(0, 4)),
  ];

  // ---- type ----------------------------------------------------------------------
  static const String fontLatin = 'Inter';
  static const String fontArabic = 'IBMPlexSansArabic';

  /// Font family for a locale ('ar' → IBM Plex Sans Arabic, everything else → Inter).
  static String fontFor(String locale) =>
      locale == 'ar' ? fontArabic : fontLatin;

  /// The mockups use Inter for Latin text and IBM Plex Sans Arabic for Arabic.
  static TextTheme textTheme(String locale) {
    final family = fontFor(locale);
    TextStyle style(double size, FontWeight weight, Color color,
            {double? height}) =>
        TextStyle(
          fontFamily: family,
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: 0,
        );

    return TextTheme(
      displayLarge: style(40, FontWeight.w800, ink),
      displayMedium: style(34, FontWeight.w800, ink),
      displaySmall: style(28, FontWeight.w700, ink),
      headlineMedium: style(26, FontWeight.w700, ink),
      headlineSmall: style(24, FontWeight.w700, ink),
      titleLarge: style(20, FontWeight.w700, ink),
      titleMedium: style(18, FontWeight.w700, ink),
      titleSmall: style(16, FontWeight.w600, ink),
      bodyLarge: style(16, FontWeight.w400, body),
      bodyMedium: style(15, FontWeight.w400, body),
      bodySmall: style(14, FontWeight.w400, muted),
      labelLarge: style(15, FontWeight.w600, ink),
      labelMedium: style(13, FontWeight.w600, ink),
      labelSmall: style(12, FontWeight.w600, subtle),
    );
  }
}

/// The design canvas every mockup is drawn on.
const double kDesignWidth = 390;
const double kDesignHeight = 844;

/// Widest the canvas may render on a tablet, foldable or landscape window (logical pixels).
///
/// A 390 px phone layout stretched to a 1280 px tablet would have 56 px body text; capping the
/// frame keeps it phone-shaped and centred instead.
const double kDesignMaxFrameWidth = 480;

/// Upper bound on the OS font-scale multiplier inside a [DesignFrame].
///
/// The canvas is already scaled to the device, so an unbounded text scale would scale type
/// twice and overflow every fixed-height pill and button the mockups draw.
const double kDesignMaxTextScale = 1.15;
