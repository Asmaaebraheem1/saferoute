import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/risk.dart';
import '../../trips/domain/trip.dart';

// The hhea ascent/descent pair of each family — the ratio CSS lays an inline box out with.
const double _interAscent = 0.96875;
const double _interDescent = 0.2412109375;
const double _plexAscent = 1.085;
const double _plexDescent = 0.415;

/// The line box CSS gives a text run whose `line-height` is `normal`.
///
/// The mockups never set `line-height`, so every block sits on Chrome's
/// `round(ascent x size) + round(descent x size)` box — 19 px for a 15 px Inter label, 24 px
/// for a 16 px Plex one — not the box Flutter derives from the same font (it rounds the sum
/// instead of each half, and uses the OS/2 win metrics rather than hhea). That half-pixel
/// lands on a different baseline and shifts every following block, so the height is pinned
/// with a forced strut: `TextStyle.height` alone can never go below the font's own line box.
StrutStyle _cssStrut(BuildContext context, double size) {
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  final ascent = arabic ? _plexAscent : _interAscent;
  final descent = arabic ? _plexDescent : _interDescent;
  final line = (ascent * size).round() + (descent * size).round();
  return StrutStyle(
    fontFamily: Tokens.fontFor(Localizations.localeOf(context).languageCode),
    fontSize: size,
    height: line / size,
    forceStrutHeight: true,
  );
}

/// Port of `design/en/Route.html` — endpoints card, map card, route options.
class RoutePage extends StatefulWidget {
  const RoutePage({
    super.key,
    required this.plan,
    required this.selected,
    this.destName,
    this.originName,
  });

  final TripPlan plan;
  final RouteOption selected;
  final String? destName;
  final String? originName;

  @override
  State<RoutePage> createState() => _RoutePageState();
}

class _RoutePageState extends State<RoutePage> {
  late RouteOption _selected = widget.selected;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          Tokens.s10,
          DesignLayout.topGap(context),
          Tokens.s10,
          Tokens.s14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---- header ------------------------------------------------
            Row(
              children: [
                _BackChip(
                  onTap: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/home');
                    }
                  },
                ),
                const SizedBox(width: Tokens.s6),
                Expanded(
                  child: Text(
                    l.t('route.title'),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Tokens.ink,
                    ),
                    strutStyle: _cssStrut(context, 24),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Tokens.s7),

            // ---- from / to ---------------------------------------------
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: Tokens.s8,
                vertical: Tokens.s2,
              ),
              decoration: BoxDecoration(
                color: Tokens.surface,
                borderRadius: BorderRadius.circular(Tokens.r2xl),
                border: Border.all(color: Tokens.line),
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: 44,
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Tokens.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: Tokens.s6),
                        Expanded(
                          child: Text(
                            widget.originName == null ||
                                    widget.originName!.isEmpty
                                ? l.t('route.from')
                                : widget.originName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              color: Tokens.ink,
                            ),
                            strutStyle: _cssStrut(context, 15),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(height: 1, color: Tokens.lineSoft),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => context.push('/search'),
                    child: SizedBox(
                      height: 44,
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Tokens.ink,
                              borderRadius: BorderRadius.circular(Tokens.r3),
                            ),
                          ),
                          const SizedBox(width: Tokens.s6),
                          Expanded(
                            child: Text(
                              widget.destName == null ||
                                      widget.destName!.isEmpty
                                  ? l.t('check.destination')
                                  : widget.destName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Tokens.ink,
                              ),
                              strutStyle: _cssStrut(context, 15),
                            ),
                          ),
                          const SizedBox(width: Tokens.s3),
                          Text(
                            l.t('route.change'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Tokens.primary,
                            ),
                            strutStyle: _cssStrut(context, 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Tokens.s7),

            // ---- map ---------------------------------------------------
            _RouteMapCard(safestSelected: _selected.label == 'safest'),
            const SizedBox(height: Tokens.s7),

            // ---- route options -----------------------------------------
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < widget.plan.routes.length; i++) ...[
                      if (i > 0) const SizedBox(height: Tokens.s7),
                      _RouteRow(
                        route: widget.plan.routes[i],
                        name: widget.plan.routes[i].label == 'safest'
                            ? l.t('result.safest')
                            : l.t('result.alternative'),
                        meta: [
                          formatDuration(
                            widget.plan.routes[i].durationMin.toDouble(),
                          ),
                          l.t(
                            widget.plan.routes[i].label == 'safest'
                                ? 'route.meta.avoids'
                                : 'route.meta.passes',
                            {
                              'count':
                                  '${widget.plan.routes[i].hotspots.length}',
                            },
                          ),
                          if (widget.plan.routes[i].conditionRisk != null)
                            l.t('route.meta.conditions', {
                              'pct': percentLabel(
                                (widget.plan.routes[i].conditionRisk ?? 0) /
                                    100,
                              ),
                            }),
                        ].join(' · '),
                        level: l.riskBand(widget.plan.routes[i].riskBand),
                        selected: identical(widget.plan.routes[i], _selected) ||
                            widget.plan.routes[i].label == _selected.label,
                        onTap: () => setState(
                          () => _selected = widget.plan.routes[i],
                        ),
                      ),
                    ],
                    if (widget.plan.conditionRisk != null) ...[
                      const SizedBox(height: Tokens.s6),
                      Text(
                        l.t('route.note'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Tokens.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: Tokens.s7),

            // ---- share + start -----------------------------------------
            // The mockup's footer is a flex row with `align-items: stretch`: the 58px button
            // starts at the top of the row, level with the 60px (58 + 1px border) chip.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  button: true,
                  label: l.t('summary.share'),
                  child: GestureDetector(
                    onTap: () => context.push(
                      '/share',
                      extra: {
                        'tripId': widget.plan.tripId,
                        'route': _selected,
                      },
                    ),
                    child: Container(
                      // 58px + 1px border each side, as the mockup paints it.
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Tokens.surface,
                        borderRadius: BorderRadius.circular(Tokens.r2xl),
                        border: Border.all(color: Tokens.lineStrong),
                      ),
                      child: const Icon(
                        Icons.share_outlined,
                        size: 22,
                        color: Tokens.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: Tokens.s5),
                Expanded(
                  child: GestureDetector(
                    onTap: () => context.push(
                      '/drive',
                      extra: {
                        'plan': widget.plan,
                        'selected': _selected,
                      },
                    ),
                    child: Container(
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Tokens.primary,
                        borderRadius: BorderRadius.circular(Tokens.r2xl),
                      ),
                      child: Text(
                        l.t('route.go'),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Tokens.surface,
                        ),
                        strutStyle: _cssStrut(context, 17),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------
// Page-local widgets mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

/// The mockup's inline back chevron, copied verbatim.
class _Chevron extends StatelessWidget {
  const _Chevron({required this.mirrored});

  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final icon = SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" '
      'viewBox="0 0 24 24" fill="none" stroke="#0F1B2D" stroke-width="2.4" '
      'stroke-linecap="round"><path d="M15 18 9 12l6-6"/></svg>',
      width: 20,
      height: 20,
    );
    // The chip centres a 20 px glyph; without this the svg would be stretched to fill it.
    if (!mirrored) return Center(child: icon);
    return Center(
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()..scale(-1.0, 1.0),
        child: icon,
      ),
    );
  }
}

class _BackChip extends StatelessWidget {
  const _BackChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).t('common.back'),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          // The mockup sets 48px + a 1px border with CSS content-box sizing, so the painted
          // chip is 50px wide. Flutter draws borders inside the box, hence 50 here.
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          // The mockup's own 20 px chevron (`viewBox 0 0 24 24`, stroke 2.4), mirrored in
          // Arabic. Material's chevron sits on a different grid and stroke weight, which
          // shows up as a halo of wrong pixels around it.
          child: _Chevron(
            mirrored: Directionality.of(context) == TextDirection.rtl,
          ),
        ),
      ),
    );
  }
}

/// The mockup's map card: `height:300px`, `border-radius:22px`, `overflow:hidden`,
/// `border:1px solid #E6EAF0`, filled with the design's own `route.svg` — which already
/// carries the city, the risk glows, both route lines and the endpoint markers — plus the
/// selection highlight painted on top.
class _RouteMapCard extends StatelessWidget {
  const _RouteMapCard({required this.safestSelected});

  /// Whether the highlighted line should be the safest route (the mockup's default).
  final bool safestSelected;

  /// The `route.svg` viewBox.
  static const Rect viewBox = Rect.fromLTWH(80, 150, 310, 265);

  /// The mockup's `<svg width="350" height="300">`. The card's 1 px border leaves a
  /// 348 × 300 content box, so the design lets the art overflow (and clips) 2 px on the
  /// right; keeping the 350 × 300 box is what makes the viewBox scale by 1.129 instead
  /// of 1.123, which is a 2 px difference at the right edge.
  static const Size artSize = Size(350, 300);

  @override
  Widget build(BuildContext context) {
    return Container(
      // 300 px of map + the mockup's 1 px border on each side (CSS border-box).
      height: 302,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        child: Stack(
          children: [
            // The design's own vector art: streets, parks, water, street codes, risk
            // glows, both route lines and the origin/destination markers, at the
            // mockup's 350 × 300 svg box.
            // `position:absolute;inset:0` with an explicit width is resolved from the
            // inline edge — left in English, right in Arabic — so the art hangs 2 px
            // over the card's content box on the opposite side per language.
            PositionedDirectional(
              start: 0,
              top: 0,
              width: _RouteMapCard.artSize.width,
              height: _RouteMapCard.artSize.height,
              child: SvgPicture.asset(
                'assets/map/route.svg',
                fit: BoxFit.fill,
                width: _RouteMapCard.artSize.width,
                height: _RouteMapCard.artSize.height,
              ),
            ),
            // Selection: the chosen route line and the danger ring stay on top.
            Positioned.fill(
              child: CustomPaint(
                painter: _RouteHighlightPainter(safestSelected: safestSelected),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two route lines the mockup draws on the map card, highlighted by selection.
///
/// `route.svg` carries both lines, the danger ring and the endpoint markers, so the backdrop
/// already renders them; this painter only re-strokes the lines with the colour and width the
/// mockup's own `pick` state gives them (`#2B59D9`/7 for the chosen one, `#A9B4C4`/5 for the
/// other). With the safest route selected — the state the mockup shows — the result is
/// pixel-identical to the art.
class _RouteHighlightPainter extends CustomPainter {
  const _RouteHighlightPainter({required this.safestSelected});

  final bool safestSelected;

  /// `M180 400 C 215 370, 245 340, 265 318 S 320 230, 350 195` (the "fast" line).
  static final Path _via = Path()
    ..moveTo(180, 400)
    ..cubicTo(215, 370, 245, 340, 265, 318)
    ..cubicTo(285, 296, 320, 230, 350, 195);

  /// `M180 400 C 110 370, 100 290, 140 250 S 300 175, 350 195` (the "safe" line).
  static final Path _safe = Path()
    ..moveTo(180, 400)
    ..cubicTo(110, 370, 100, 290, 140, 250)
    ..cubicTo(180, 210, 300, 175, 350, 195);

  static const Color _chosen = Tokens.primary;
  static const Color _other = Color(0xFFA9B4C4);

  @override
  void paint(Canvas canvas, Size size) {
    const box = _RouteMapCard.viewBox;
    final scale = math.min(size.width / box.width, size.height / box.height);
    canvas.save();
    canvas.translate(
      (size.width - box.width * scale) / 2,
      (size.height - box.height * scale) / 2,
    );
    canvas.scale(scale);
    canvas.translate(-box.left, -box.top);

    void line(Path path, Color colour, double width) {
      canvas.drawPath(
        path,
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }

    // The safe line is the one the page highlights when the safest route is chosen.
    line(_safe, safestSelected ? _chosen : _other, safestSelected ? 7 : 5);
    line(_via, safestSelected ? _other : _chosen, safestSelected ? 5 : 7);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RouteHighlightPainter oldDelegate) =>
      oldDelegate.safestSelected != safestSelected;
}

class _RouteRow extends StatelessWidget {
  const _RouteRow({
    required this.route,
    required this.name,
    required this.meta,
    required this.level,
    required this.selected,
    required this.onTap,
  });

  final RouteOption route;
  final String name;
  final String meta;
  final String level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: Tokens.s7,
          vertical: Tokens.s6,
        ),
        decoration: BoxDecoration(
          color: selected ? Tokens.primaryTint : Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
          border: Border.all(
            color: selected ? Tokens.primary : Tokens.line,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 44,
              decoration: BoxDecoration(
                color: Tokens.bandColor(route.riskBand),
                borderRadius: BorderRadius.circular(Tokens.r9),
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Tokens.ink,
                    ),
                    strutStyle: _cssStrut(context, 16),
                  ),
                  const SizedBox(height: Tokens.s1),
                  Text(
                    meta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Tokens.muted),
                    strutStyle: _cssStrut(context, 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Tokens.s3),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Tokens.r12,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: Tokens.bandTint(route.riskBand),
                borderRadius: BorderRadius.circular(Tokens.rPill),
              ),
              child: Text(
                level,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Tokens.bandInk(route.riskBand),
                ),
                strutStyle: _cssStrut(context, 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
