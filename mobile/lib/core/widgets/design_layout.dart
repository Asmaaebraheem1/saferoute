import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'design_frame.dart';

/// Spacing rules taken from the mockups, so every screen starts its content at the same point.
///
/// The mockups draw a 390 x 844 frame whose top padding (usually `54`) *includes* the status
/// bar. The app therefore draws edge to edge (`main.dart` calls
/// `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)`), which puts the body at the
/// top of the screen — so the mockup's `54` is used literally and pages must not wrap their
/// content in `SafeArea(top: …)`.
///
/// **Insets are converted to design units.** Inside a [DesignFrame] one design pixel is
/// `scale` logical pixels, while `MediaQuery.padding` reports logical pixels. A 44 px notch
/// on a 320 px-wide phone is therefore 53 design pixels, not 44 — and a page that used the raw
/// number would draw its first block under the notch. [topGap] does that arithmetic (and
/// keeps the mockup's own 54 as a floor), so the notch is cleared on every device while the
/// 390-class device still lands exactly on the design's baseline.
class DesignLayout {
  const DesignLayout._();

  /// Height of the mockups' top area (status bar + gap), in design pixels.
  static const double topInset = 54;

  /// How much of the status bar the mockup's own 54 already accounts for, in design pixels.
  ///
  /// The mockups are drawn without a real status bar; on the 390 x 844 reference device the
  /// inset is ~24 logical px, which is what the design's padding implicitly leaves room for.
  static const double _assumedStatusBar = 24;

  /// Top padding a page needs to land on the mockup's first baseline while clearing the notch.
  ///
  /// `54` on the reference device (where the status bar is already inside it), and
  /// `54 + (inset - 24) / scale` on a device with a deeper cut-out, so nothing hides under it.
  static double topGap(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).top;
    final scale = DesignScale.scaleOf(context);
    final extra = (inset - _assumedStatusBar * scale) / scale;
    return topInset + math.max(0.0, extra);
  }

  /// Bottom padding a page needs so its last block clears the gesture bar / navigation bar.
  ///
  /// The mockups end at `28`; a device with a home indicator needs more, in design units.
  static double bottomGap(BuildContext context, {double designBottom = 28}) {
    final inset = MediaQuery.paddingOf(context).bottom;
    final scale = DesignScale.scaleOf(context);
    final extra = inset / scale;
    return designBottom + math.max(0.0, extra);
  }

  /// The mockups' usual page padding: `54px 20px 28px` (status bar included).
  static EdgeInsets pagePadding(BuildContext context,
      {double horizontal = 20, double bottom = 28}) {
    return EdgeInsets.fromLTRB(
      horizontal,
      topGap(context),
      horizontal,
      bottomGap(context, designBottom: bottom),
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
      bottomGap(context, designBottom: bottom),
    );
  }
}
