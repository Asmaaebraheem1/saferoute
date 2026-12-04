import 'package:flutter/widgets.dart';

/// Spacing rules taken from the mockups, so every screen starts its content at the same point.
///
/// The mockups draw a 390 x 844 frame whose top padding (usually `54`) *includes* the status
/// bar. The app therefore draws edge to edge (`main.dart` calls
/// `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)`), which puts the body at the
/// top of the screen — so the mockup's `54` is used literally and pages must not wrap their
/// content in `SafeArea(top: …)`.
class DesignLayout {
  const DesignLayout._();

  /// Height of the mockups' top area (status bar + gap), in design pixels.
  static const double topInset = 54;

  /// Top padding a page needs to land on the mockup's first baseline.
  ///
  /// The value is literal: the status bar is drawn over the app, never subtracted, otherwise the
  /// whole screen shifts by the height of the status bar.
  static double topGap(BuildContext context) => topInset;

  /// The mockups' usual page padding: `54px 20px 28px` (status bar included).
  static EdgeInsets pagePadding(BuildContext context,
      {double horizontal = 20, double bottom = 28}) {
    return EdgeInsets.fromLTRB(
      horizontal,
      topGap(context),
      horizontal,
      bottom,
    );
  }

  /// Same, but direction aware (the Arabic layouts mirror the horizontal padding).
  static EdgeInsetsDirectional pagePaddingDirectional(
    BuildContext context, {
    double horizontal = 20,
    double bottom = 28,
  }) {
    return EdgeInsetsDirectional.fromSTEB(
      horizontal,
      topGap(context),
      horizontal,
      bottom,
    );
  }
}
