import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Runtime helpers for the mockup compiler (`scripts/mockup_to_flutter.py`).
///
/// The generated `*_design.dart` files describe the HTML mockup box-for-box: every number
/// here is copied from the mockup's inline CSS. These helpers only translate CSS vocabulary
/// to Flutter widgets, so the generator stays readable and the mapping stays testable:
///
/// ```dart
/// dBox(
///   padding: const EdgeInsets.all(16),
///   radius: 18,
///   colour: 0xFF2B59D9,
///   child: dText(l.primaryLabel, size: 17, weight: 700, colour: 0xFFFFFFFF),
/// )
/// ```
///
/// Colours are always ARGB ints (`0xFFRRGGBB`) as written in the mockup CSS.
class DesignKit {
  const DesignKit._();

  /// Design canvas the mockups are drawn on (390 × 844 @2x).
  static const double canvasWidth = 390;
  static const double canvasHeight = 844;

  /// The mockup `<a href="#">` elements are the clickable blocks.
  static Widget link({required Widget child, VoidCallback? onTap}) =>
      _Tappable(onTap: onTap, child: child);

  /// The mockup's `<button>` element.
  static Widget button({required Widget child, VoidCallback? onTap}) =>
      _Tappable(onTap: onTap, child: child);
}

/// A tappable wrapper that does not change the layout when [onTap] is null.
class _Tappable extends StatelessWidget {
  const _Tappable({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    );
  }
}

/// A CSS box: `padding`, `margin`, `width`, `height`, `border`, `border-radius`,
/// `background`, `box-shadow`, `opacity`.
///
/// Sizing follows CSS `box-sizing:border-box` (the mockups set it on every frame):
/// [width]/[height]/[minHeight] are the *outer* size, so padding and borders are
/// subtracted from the content box instead of added to it.
Widget dBox({
  Key? key,
  EdgeInsets? padding,
  EdgeInsets? margin,
  double? width,
  double? height,
  double? minHeight,
  double? maxWidth,
  double? radius,
  BorderRadiusGeometry? borderRadius,
  bool circle = false,
  int? colour,
  Gradient? gradient,
  Border? border,
  List<BoxShadow>? shadow,
  double opacity = 1,
  AlignmentGeometry? alignment,
  Widget? child,
}) {
  if (circle) {
    radius = null;
    borderRadius = BorderRadius.circular(
      width != null && height != null
          ? (width < height ? width : height) / 2
          : 999,
    );
  }
  final pad = padding ?? EdgeInsets.zero;
  final extraWidth = pad.horizontal + _borderWidth(border, horizontal: true);
  final extraHeight = pad.vertical + _borderWidth(border, horizontal: false);

  Widget box = child ?? const SizedBox.shrink();
  if (alignment != null ||
      width != null ||
      height != null ||
      minHeight != null) {
    box = Align(alignment: alignment ?? Alignment.topLeft, child: box);
  }

  // CSS width/height are the border box: subtract padding + border from the content.
  final sizedWidth = width == null ? null : math.max(0.0, width - extraWidth);
  final sizedHeight =
      height == null ? null : math.max(0.0, height - extraHeight);
  final sizedMin =
      minHeight == null ? null : math.max(0.0, minHeight - extraHeight);
  if (sizedWidth != null || sizedHeight != null || sizedMin != null) {
    box = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: sizedWidth ?? 0,
        maxWidth: sizedWidth ?? double.infinity,
        minHeight: sizedMin ?? sizedHeight ?? 0,
        maxHeight: sizedHeight ?? double.infinity,
      ),
      child: box,
    );
  }

  box = Padding(padding: pad, child: box);

  final decoration = (colour != null || gradient != null || border != null)
      ? BoxDecoration(
          color: colour == null ? null : Color(colour),
          gradient: gradient,
          border: border,
          borderRadius: borderRadius ??
              (radius == null ? null : BorderRadius.circular(radius)),
          boxShadow: shadow,
        )
      : (borderRadius != null || radius != null || shadow != null)
          ? BoxDecoration(
              borderRadius: borderRadius ??
                  (radius == null ? null : BorderRadius.circular(radius)),
              boxShadow: shadow,
            )
          : null;
  if (decoration != null) {
    box = DecoratedBox(decoration: decoration, child: box);
  }

  if (maxWidth != null) {
    box = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: box,
    );
  }

  if (margin != null) {
    box = Padding(padding: margin, child: box);
  }
  if (opacity != 1) box = Opacity(opacity: opacity, child: box);

  return KeyedSubtree(key: key, child: box);
}

double _borderWidth(Border? border, {required bool horizontal}) {
  if (border == null) return 0;
  final widths = [
    border.top.width,
    border.right.width,
    border.bottom.width,
    border.left.width,
  ];
  if (widths.every((w) => w == widths.first)) {
    return horizontal ? widths.first * 2 : widths.first * 2;
  }
  return horizontal
      ? border.left.width + border.right.width
      : border.top.width + border.bottom.width;
}

/// A row/column/stack (the mockup's flex `display:flex` container).
///
/// [mainAxis] and [crossAxis] are CSS `justify-content` / `align-items`. Gaps are
/// implemented with sized children (not `spacing:`) so the layout matches HTML when
/// a child is itself an `Expanded`.
Widget dFlex({
  Key? key,
  required Axis direction,
  double gap = 0,
  MainAxisAlignment mainAxis = MainAxisAlignment.start,
  CrossAxisAlignment crossAxis = CrossAxisAlignment.center,
  MainAxisSize mainSize = MainAxisSize.max,
  bool wrap = false,
  TextDirection? textDirection,
  required List<Widget> children,
}) {
  if (wrap) {
    return Wrap(
      key: key,
      spacing: gap,
      runSpacing: gap,
      alignment: _wrapAlignment(mainAxis),
      crossAxisAlignment: _wrapCross(crossAxis),
      textDirection: textDirection,
      children: children,
    );
  }
  final spaced = gap == 0 ? children : _withGap(children, gap, direction);
  return Flex(
    key: key,
    direction: direction,
    mainAxisAlignment: mainAxis,
    crossAxisAlignment: crossAxis,
    mainAxisSize: mainSize,
    textDirection: textDirection,
    children: spaced,
  );
}

Widget dRow({
  Key? key,
  double gap = 0,
  MainAxisAlignment mainAxis = MainAxisAlignment.start,
  CrossAxisAlignment crossAxis = CrossAxisAlignment.center,
  MainAxisSize mainSize = MainAxisSize.max,
  TextDirection? textDirection,
  required List<Widget> children,
}) =>
    dFlex(
      key: key,
      direction: Axis.horizontal,
      gap: gap,
      mainAxis: mainAxis,
      crossAxis: crossAxis,
      mainSize: mainSize,
      textDirection: textDirection,
      children: children,
    );

Widget dColumn({
  Key? key,
  double gap = 0,
  MainAxisAlignment mainAxis = MainAxisAlignment.start,
  CrossAxisAlignment crossAxis = CrossAxisAlignment.center,
  MainAxisSize mainSize = MainAxisSize.max,
  required List<Widget> children,
}) =>
    dFlex(
      key: key,
      direction: Axis.vertical,
      gap: gap,
      mainAxis: mainAxis,
      crossAxis: crossAxis,
      mainSize: mainSize,
      children: children,
    );

/// A CSS grid with equal columns (`grid-template-columns: repeat(n, minmax(0,1fr))`).
Widget dGrid({
  Key? key,
  required int columns,
  double gap = 0,
  required List<Widget> children,
}) {
  if (columns <= 1) return dColumn(key: key, gap: gap, children: children);
  final rows = <Widget>[];
  for (var i = 0; i < children.length; i += columns) {
    final slice = children.sublist(i, math.min(i + columns, children.length));
    rows.add(Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var c = 0; c < columns; c++)
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: c == 0 ? 0 : gap / 2,
                end: c == columns - 1 ? 0 : gap / 2,
              ),
              child: c < slice.length ? slice[c] : const SizedBox.shrink(),
            ),
          ),
      ],
    ));
  }
  return Column(
    key: key,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var r = 0; r < rows.length; r++) ...[
        if (r > 0) SizedBox(height: gap),
        rows[r],
      ],
    ],
  );
}

/// A CSS text run.
///
/// Sizes are literal mockup values (`font-size:17px` → `size: 17`); [height] is the CSS
/// `line-height` (unitless multipliers are applied to [size] by the generator).
Widget dText(
  String data, {
  Key? key,
  double size = 14,
  int weight = 400,
  int colour = 0xFF0F1B2D,
  double? height,
  double letterSpacing = 0,
  TextAlign? align,
  bool softWrap = true,
  int? maxLines,
  TextOverflow overflow = TextOverflow.clip,
  TextDirection? textDirection,
  String? family,
}) {
  return Text(
    data,
    key: key,
    textAlign: align,
    textDirection: textDirection,
    softWrap: softWrap,
    maxLines: maxLines,
    overflow: overflow,
    style: dTextStyle(
      size: size,
      weight: weight,
      colour: colour,
      height: height,
      letterSpacing: letterSpacing,
      family: family,
    ),
  );
}

/// The [TextStyle] equivalent of a mockup text run (so generated code can merge styles).
TextStyle dTextStyle({
  double size = 14,
  int weight = 400,
  int colour = 0xFF0F1B2D,
  double? height,
  double letterSpacing = 0,
  String? family,
}) {
  return TextStyle(
    fontSize: size,
    fontWeight: _weight(weight),
    color: Color(colour),
    height: height == null ? null : height / size,
    letterSpacing: letterSpacing,
    fontFamily: family,
  );
}

FontWeight _weight(int weight) => switch (weight) {
      <= 100 => FontWeight.w100,
      <= 200 => FontWeight.w200,
      <= 300 => FontWeight.w300,
      <= 400 => FontWeight.w400,
      <= 500 => FontWeight.w500,
      <= 600 => FontWeight.w600,
      <= 700 => FontWeight.w700,
      <= 800 => FontWeight.w800,
      _ => FontWeight.w900,
    };

/// A stack (`position:relative` container with absolutely positioned children).
Widget dStack({
  Key? key,
  AlignmentGeometry alignment = AlignmentDirectional.topStart,
  Clip clipBehaviour = Clip.none,
  double? width,
  double? height,
  required List<Widget> children,
}) =>
    SizedBox(
      key: key,
      width: width,
      height: height,
      child: Stack(
          alignment: alignment,
          clipBehavior: clipBehaviour,
          children: children),
    );

/// An absolutely positioned child (`position:absolute` + `top/left/right/bottom`).
///
/// `bottom` is measured from the bottom of the enclosing [dStack]; [fit] mirrors
/// `left:0;right:0` (a full-width child) and `top:0;bottom:0` (a full-height child).
Widget dPositioned({
  Key? key,
  double? top,
  double? left,
  double? right,
  double? bottom,
  double? width,
  double? height,
  required Widget child,
}) =>
    Positioned(
      key: key,
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      width: width,
      height: height,
      child: child,
    );

/// The mockup's inline `<svg>` with the markup copied verbatim.
///
/// [width]/[height] are the mockup's svg attributes; the svg itself carries its own
/// `viewBox`, so it scales exactly like the browser does.
Widget dSvg(
  String markup, {
  Key? key,
  required double width,
  required double height,
  bool mirrored = false,
  int? currentColour,
  AlignmentGeometry alignment = Alignment.center,
}) {
  // `stroke="currentColor"` inherits the parent's CSS `color`; the mockups use it for the
  // option tiles, whose icon colour flips with the selected state.
  final resolved = currentColour == null
      ? markup
      : markup.replaceAll(
          'currentColor',
          '#${(currentColour & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
        );
  Widget picture = SvgPicture.string(
    resolved,
    width: width,
    height: height,
    fit: BoxFit.contain,
    alignment: alignment,
  );
  if (mirrored) {
    picture = Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()..scale(-1.0, 1.0),
      child: picture,
    );
  }
  return SizedBox(width: width, height: height, child: picture);
}

/// A paragraph whose inline runs (`<a>`, `<b>`, …) carry their own style.
///
/// The mockup writes these as one `<span>` with a nested `<a>` — "No account yet?
/// **Sign up**" — so they have to stay one text run, not two boxes.
Widget dRich({
  Key? key,
  required List<InlineSpan> spans,
  TextStyle? style,
  TextAlign? align,
  TextDirection? textDirection,
}) =>
    Text.rich(
      TextSpan(style: style, children: spans),
      key: key,
      textAlign: align,
      textDirection: textDirection,
    );

/// A CSS `display:flex;flex-wrap:wrap` container.
Widget dWrap({
  Key? key,
  WrapAlignment alignment = WrapAlignment.start,
  WrapCrossAlignment crossAxisAlignment = WrapCrossAlignment.center,
  double gap = 0,
  required List<Widget> children,
}) =>
    Wrap(
      key: key,
      alignment: alignment,
      crossAxisAlignment: crossAxisAlignment,
      spacing: gap,
      runSpacing: gap,
      children: children,
    );

/// A CSS `flex:none` child inside a [dFlex].
Widget dNone({required Widget child}) => child;

/// A CSS `flex:1` child inside a [dFlex].
Widget dFlex1({required Widget child}) => Expanded(child: child);

/// Vertical spacing between flex children (used for `gap`).
List<Widget> _withGap(List<Widget> children, double gap, Axis direction) {
  final out = <Widget>[];
  for (var i = 0; i < children.length; i++) {
    if (i > 0) {
      out.add(direction == Axis.horizontal
          ? SizedBox(width: gap)
          : SizedBox(height: gap));
    }
    out.add(children[i]);
  }
  return out;
}

WrapAlignment _wrapAlignment(MainAxisAlignment value) => switch (value) {
      MainAxisAlignment.center => WrapAlignment.center,
      MainAxisAlignment.end => WrapAlignment.end,
      MainAxisAlignment.spaceBetween => WrapAlignment.spaceBetween,
      MainAxisAlignment.spaceAround => WrapAlignment.spaceAround,
      MainAxisAlignment.spaceEvenly => WrapAlignment.spaceEvenly,
      _ => WrapAlignment.start,
    };

WrapCrossAlignment _wrapCross(CrossAxisAlignment value) => switch (value) {
      CrossAxisAlignment.center => WrapCrossAlignment.center,
      CrossAxisAlignment.end => WrapCrossAlignment.end,
      _ => WrapCrossAlignment.start,
    };

/// The mockup's screen: the fixed 390 × 844 frame, drawn at the mockup's own numbers.
///
/// The mockups are a `<div style="width:390px;height:844px;padding:72px 24px 32px;
/// overflow:hidden">` with no status bar (CSS has none). So the frame is laid out at
/// exactly 390 × 844 — never scaled up, only shrunk if the device is narrower — and the
/// top inset loses the real status-bar height, which keeps every gap between blocks
/// identical to the mockup while clearing the notch.
class DesignPage extends StatelessWidget {
  const DesignPage({
    super.key,
    required this.child,
    this.width = DesignKit.canvasWidth,
    this.height = DesignKit.canvasHeight,
    this.top = 54,
    this.horizontal = 24,
    this.bottom = 32,
    this.background,
    this.scrollable = false,
  });

  final Widget child;

  /// The mockup frame's `width`/`height` in CSS pixels.
  final double width;
  final double height;

  /// The mockup's `padding: top horizontal bottom`, in CSS pixels.
  final double top;
  final double horizontal;
  final double bottom;

  /// The frame fill (gradient or flat colour), from the mockup's `background`.
  final Widget? background;

  /// Mockups taller than one screen opt into scrolling; these eight do not.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final statusBar = MediaQuery.paddingOf(context).top;
    final body = Padding(
      padding: EdgeInsets.fromLTRB(
        horizontal,
        math.max(0.0, top - statusBar),
        horizontal,
        bottom,
      ),
      child: scrollable ? SingleChildScrollView(child: child) : child,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRect(
          child: Stack(
            children: [
              if (background != null) Positioned.fill(child: background!),
              Positioned.fill(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// The mockups' page frame: a fixed 390 × 844 canvas scaled to the device width.
///
/// The mockup top padding already includes the status bar, so the frame is *not*
/// wrapped in `SafeArea`: `padding:54px 24px 32px` starts 54 px from the top of the
/// body, exactly like the browser.
class DesignCanvas extends StatelessWidget {
  const DesignCanvas({
    super.key,
    required this.child,
    this.background,
    this.height = DesignKit.canvasHeight,
  });

  final Widget child;
  final int? background;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : DesignKit.canvasWidth;
        final available =
            constraints.maxHeight.isFinite ? constraints.maxHeight : height;
        final scale = width / DesignKit.canvasWidth;
        final designHeight = math.max(height, available / scale);
        return ClipRect(
          child: SizedBox(
            width: width,
            height: available,
            child: ColoredBox(
              color:
                  background == null ? Colors.transparent : Color(background!),
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: DesignKit.canvasWidth,
                  height: designHeight,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
