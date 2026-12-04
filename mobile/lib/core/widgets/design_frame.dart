import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Lays a screen out on the 390 × 844 design canvas and scales it to the device width.
///
/// The HTML mockups are fixed-size 390 × 844 frames with absolute positions; using this
/// frame keeps every coordinate, radius and font size identical to the design.
class DesignFrame extends StatelessWidget {
  const DesignFrame({
    super.key,
    required this.child,
    this.height = kDesignHeight,
    this.alignment = Alignment.topLeft,
  });

  /// Widget built in design units (0..390 wide).
  final Widget child;

  /// Design-space height. Use a larger value for screens that extend past the mockup.
  final double height;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : kDesignWidth;
        final available =
            constraints.maxHeight.isFinite ? constraints.maxHeight : height;
        final scale = width / kDesignWidth;
        final designHeight = math.max(height, available / scale);
        return ClipRect(
          child: SizedBox(
            width: width,
            height: available,
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: kDesignWidth,
                height: designHeight,
                child: child,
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
