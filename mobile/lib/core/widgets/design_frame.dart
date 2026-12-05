import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Publishes the design→device scale so pages can convert system insets to design units.
///
/// The mockups are drawn on a fixed 390 × 844 canvas and the app reproduces them by scaling
/// that canvas to the device (`Transform.scale`). The consequence is that a system inset —
/// which Flutter reports in *logical* pixels — is not the same number inside the canvas: a
/// 24 px status bar is `24 / scale` design pixels. `DesignLayout.topGap`/`bottomGap` read this
/// widget to make that conversion, so no page has to know the scale.
class DesignScale extends InheritedWidget {
  const DesignScale({
    super.key,
    required this.scale,
    required this.availableWidth,
    required this.availableHeight,
    required super.child,
  });

  /// Logical pixels per design pixel. `< 1` on screens narrower than 390, `> 1` on wider ones.
  final double scale;

  /// The space the frame was given, in logical pixels.
  final double availableWidth;
  final double availableHeight;

  static DesignScale? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesignScale>();

  /// The current scale, or `1.0` when a page is rendered outside a frame (tests, previews).
  static double scaleOf(BuildContext context) => maybeOf(context)?.scale ?? 1.0;

  @override
  bool updateShouldNotify(DesignScale oldWidget) =>
      oldWidget.scale != scale ||
      oldWidget.availableWidth != availableWidth ||
      oldWidget.availableHeight != availableHeight;
}

/// Lays a screen out on the 390 × 844 design canvas and scales it to the device.
///
/// The HTML mockups are fixed-size 390 × 844 frames with absolute positions; using this
/// frame keeps every coordinate, radius and font size identical to the design.
///
/// Three things make it fit *every* phone instead of only a 390 × 844 one:
///
/// 1. **It never clips.** The scale is `min(width / 390, height / 844)`, so a short or wide
///    screen (a landscape phone, a small 320 × 480 device, a tablet) shrinks the whole frame
///    instead of cutting its bottom half off. Only screens that are wider than they are tall
///    letterbox, and they centre.
/// 2. **It caps the canvas width on large screens.** A 1280 px tablet does not stretch a
///    390 px phone layout to 1280 px; the frame stays phone-shaped and centred (`maxWidth`).
/// 3. **It clamps the OS font scale.** The canvas is already scaled by the device, so an
///    unbounded `textScaleFactor` would scale the type twice and overflow every fixed-height
///    pill. It is clamped to [1.0, 1.15] — enough to honour a large-font preference without
///    breaking the measurements the design depends on.
class DesignFrame extends StatelessWidget {
  const DesignFrame({
    super.key,
    required this.child,
    this.height = kDesignHeight,
    this.alignment = Alignment.topLeft,
    this.maxWidth = kDesignMaxFrameWidth,
  });

  /// Widget built in design units (0..390 wide).
  final Widget child;

  /// Design-space height. Use a larger value for screens that extend past the mockup.
  final double height;
  final Alignment alignment;

  /// Widest the canvas may become on tablets / foldables, in logical pixels.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : kDesignWidth;
        final availableHeight =
            constraints.maxHeight.isFinite ? constraints.maxHeight : height;
        final frameWidth = math.min(availableWidth, maxWidth);

        // Fit inside both dimensions: width drives phones, height rescues landscape and
        // small phones. Never `width` alone, or the design's bottom is clipped.
        final scale = math.min(
          frameWidth / kDesignWidth,
          availableHeight / height,
        );

        final designHeight = math.max(height, availableHeight / scale);
        final renderedWidth = kDesignWidth * scale;

        return MediaQuery.withClampedTextScaling(
          minScaleFactor: 1.0,
          maxScaleFactor: kDesignMaxTextScale,
          child: DesignScale(
            scale: scale,
            availableWidth: availableWidth,
            availableHeight: availableHeight,
            child: ClipRect(
              child: SizedBox(
                width: availableWidth,
                height: availableHeight,
                // A phone is exactly `renderedWidth` wide, so this is a no-op there; on a
                // tablet or in landscape it keeps the phone-shaped canvas in the middle.
                child: Center(
                  child: SizedBox(
                    width: renderedWidth,
                    height: availableHeight,
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.topLeft,
                      // `OverflowBox` hands the child *exactly* the design canvas instead of
                      // the device's constraints. Without it the canvas would be laid out at
                      // the device width and then scaled, i.e. scaled twice, which is what
                      // shrinks every block on a device that is not 390 wide.
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: kDesignWidth,
                        maxWidth: kDesignWidth,
                        minHeight: designHeight,
                        maxHeight: designHeight,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A block of content that scrolls in design units (mockups taller than one screen).
class DesignScroll extends StatelessWidget {
  const DesignScroll({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = (constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : kDesignWidth) /
            kDesignWidth;
        return SingleChildScrollView(
          padding: padding == null
              ? null
              : EdgeInsets.fromLTRB(
                  padding!.left * scale,
                  padding!.top * scale,
                  padding!.right * scale,
                  padding!.bottom * scale,
                ),
          child: SizedBox(
            width: constraints.maxWidth,
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.topLeft,
              child: Container(
                width: kDesignWidth,
                alignment: Alignment.topLeft,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}
