import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/condition_label.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/risk.dart';
import '../../../core/widgets/design_frame.dart';
import '../../../core/widgets/risk_map.dart';
import 'bloc/map_bloc.dart';

/// Home map — the real OpenStreetMap tiles with the live cells on top, the search row at
/// `top:54`, the legend/filter row at `top:124`, the show-route + locate buttons and the
/// sheet at `bottom:28`.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MapBloc(
        ServiceLocator.instance.hotspotsRepository,
        ServiceLocator.instance.preferences,
      )..add(const MapStarted()),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  bool _showRoute = false;

  Future<void> _openFilter() async {
    await context.push('/filter');
    if (mounted) {
      // The filter screen saved its choices; reloading the map applies them.
      context.read<MapBloc>().add(const MapStarted());
    }
  }

  void _toggleRoute() {
    final route = ServiceLocator.instance.lastRoute.route;
    if (route == null || route.geometry.isEmpty) {
      context.push('/check');
      return;
    }
    setState(() => _showRoute = !_showRoute);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lastRoute = ServiceLocator.instance.lastRoute.route;
    final hasRoute = lastRoute != null && lastRoute.geometry.isNotEmpty;
    final routeVisible = _showRoute && hasRoute;

    return Scaffold(
      backgroundColor: Tokens.mapBg,
      body: BlocBuilder<MapBloc, MapState>(
        builder: (context, state) {
          final cell = state.focusCell;
          final area = state.focusArea;
          final band =
              cell?.riskBand ?? riskBandForScore(area?.worstRiskIndex ?? 0);
          final condition = conditionLabel(l, cell?.topCondition);
          final spots = area?.dangerousCells;
          final detail = condition.isNotEmpty
              ? condition
              : (spots != null
                  ? l.t('result.place.spots', {'count': '$spots'})
                  : (cell?.cellId ?? ''));
          final areaNow = area == null || area.name.isEmpty
              ? l.t('home.near.you')
              : '${l.t('home.near.you')} · ${area.name}';
          final lines = routeVisible
              ? [MapLine(points: lastRoute.geometry, width: 6)]
              : const <MapLine>[];

          return DesignFrame(
            child: Stack(
              children: [
                // ---- map ------------------------------------------------------
                Positioned.fill(
                  child: RiskMap(
                    cells: state.dangerous.isNotEmpty
                        ? state.dangerous
                        : state.cells,
                    lines: lines,
                    fitKey:
                        '${state.filter.props.join(',')}|${state.cells.length}|'
                        '$routeVisible',
                    attributionBottom: 300,
                    onCellTap: (cell) {
                      context.read<MapBloc>().add(
                            MapCellSelected(cell.cellId),
                          );
                      context.push(
                        '/place/${Uri.encodeComponent(cell.cellId)}',
                      );
                    },
                  ),
                ),

                // ---- top bar: search + alerts + settings ----------------------
                Positioned(
                  top: 54,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      Expanded(
                        child: _SearchPill(
                          hint: l.t('home.search.cta'),
                          onTap: () => context.push('/search'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _IconChip(
                        icon: _Icons.bell,
                        iconSize: _Icons.bellSize,
                        stroke: _Icons.bellStroke,
                        semantic: l.t('home.alerts'),
                        badge: true,
                        onTap: () => context.push('/alerts'),
                      ),
                      const SizedBox(width: 10),
                      _IconChip(
                        icon: _Icons.sliders,
                        iconSize: _Icons.slidersSize,
                        stroke: _Icons.slidersStroke,
                        semantic: l.t('settings.title'),
                        onTap: () => context.push('/settings'),
                      ),
                    ],
                  ),
                ),

                // ---- legend (`inset-inline-start`) ---------------------------
                PositionedDirectional(
                  top: 124,
                  start: 16,
                  child: _LegendPill(
                    safe: l.t('risk.safe'),
                    caution: l.t('risk.caution'),
                    danger: l.t('risk.danger'),
                  ),
                ),

                // ---- filter chip (`inset-inline-end`) ------------------------
                PositionedDirectional(
                  top: 124,
                  end: 16,
                  child: _FilterChip(
                    label: l.t('home.filter'),
                    onTap: _openFilter,
                  ),
                ),

                // ---- show route (`bottom:338; inset-inline-end:16`) ----------
                PositionedDirectional(
                  bottom: 338,
                  end: 16,
                  child: _RouteButton(
                    label: l.t(
                        routeVisible ? 'home.hide.route' : 'home.show.route'),
                    active: routeVisible,
                    onTap: _toggleRoute,
                  ),
                ),

                // ---- locate (`bottom:270; inset-inline-end:16`) --------------
                PositionedDirectional(
                  bottom: 270,
                  end: 16,
                  child: _IconChip(
                    icon: _Icons.locate,
                    iconSize: _Icons.locateSize,
                    stroke: _Icons.locateStroke,
                    semantic: l.t('home.locate'),
                    size: 52,
                    accent: true,
                    onTap: () =>
                        context.read<MapBloc>().add(const MapStarted()),
                  ),
                ),

                // ---- sheet ---------------------------------------------------
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 28,
                  child: _BottomCard(
                    band: band,
                    headline: cell == null && area == null
                        ? l.t('home.status.loading')
                        : l.t('risk.$band'),
                    detail: detail.isEmpty ? l.t('home.search.hint') : detail,
                    areaNow: areaNow,
                    cta: l.t('home.check.trip'),
                    route: l.t('home.route'),
                    saved: l.t('home.saved'),
                    offline: state.fromCache,
                    onStatusTap: () {
                      if (cell != null) {
                        context.push(
                          '/place/${Uri.encodeComponent(cell.cellId)}',
                        );
                      } else if (area != null) {
                        context.push(
                          '/place/${Uri.encodeComponent(area.code)}',
                          extra: area,
                        );
                      }
                    },
                    onCheck: () => context.push('/check'),
                    onRoute: () => context.push('/check'),
                    onSaved: () => context.push('/saved'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------------
// Mockup vocabulary used by the widgets below.
// ---------------------------------------------------------------------------------

/// CSS `line-height: normal`, which is what the mockups render at: a line is exactly the
/// font's own hhea ascent + descent — `1.20996` for Inter, `1.5` for IBM Plex Sans Arabic.
///
/// Flutter measures the fonts' OS/2 win metrics instead (`1.4302` / `1.729`), so every block
/// whose height comes from its text (the legend pill, the sheet's two-line headline) would be
/// 3-7 px taller than the mockup's and push its content off the design's baselines.
double _lineHeight(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar' ? 1.5 : 1.21;

/// How far Skia's baseline sits from the mockup's for a run of [size].
///
/// The browser places a line's baseline at the font's hhea ascent (Inter `0.969 em`,
/// IBM Plex Sans Arabic `1.085 em`); Skia uses the OS/2 win ascent (`1.108` / `1.128`), so a
/// label lands a fraction of its own size off the mockup's baseline in every block. The offset
/// is a pure function of the size, measured against `design/preview/*/Main.png`.
double _baselineShift(BuildContext context, double size) =>
    Localizations.localeOf(context).languageCode == 'ar'
        ? size * 0.07
        : -size * 0.03;

/// One text run of the mockup: `font-size`, `font-weight`, `color` + the design's line box.
TextStyle _run(
  BuildContext context, {
  required double fontSize,
  required FontWeight weight,
  required Color colour,
}) {
  return TextStyle(
    fontFamily: Tokens.fontFor(Localizations.localeOf(context).languageCode),
    fontSize: fontSize,
    fontWeight: weight,
    color: colour,
    height: _lineHeight(context),
    // Skia splits a line box's leading in proportion to the font's (win) ascent/descent by
    // default; the browser centres it. `even` keeps the glyphs where the mockup draws them.
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: 0,
  );
}

/// A mockup text run painted on the mockup's baseline (see [_baselineShift]).
class _Label extends StatelessWidget {
  const _Label(
    this.text, {
    required this.fontSize,
    required this.weight,
    required this.colour,
    this.overflow = TextOverflow.clip,
  });

  final String text;
  final double fontSize;
  final FontWeight weight;
  final Color colour;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: Offset(0, _baselineShift(context, fontSize)),
      child: Text(
        text,
        maxLines: 1,
        overflow: overflow,
        style: _run(
          context,
          fontSize: fontSize,
          weight: weight,
          colour: colour,
        ),
      ),
    );
  }
}

/// A CSS `box-shadow` on a white rounded box.
///
/// Flutter's `BoxShadow` blur is dropped by the renderer the design harness captures from (the
/// shadow degrades to a hard, un-blurred rectangle), so the mockup's soft shadows are painted
/// with a `MaskFilter` instead — `box-shadow: 0 8px 24px` is a Gaussian with σ = 24/2 = 12 px,
/// which is exactly what CSS means by "blur radius".
class _Shadow extends StatelessWidget {
  const _Shadow({
    required this.shadow,
    required this.radius,
    required this.child,
  });

  final List<BoxShadow> shadow;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ShadowPainter(shadow, radius),
      child: child,
    );
  }
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter(this.shadow, this.radius);

  final List<BoxShadow> shadow;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(math.min(radius, size.shortestSide / 2)),
    );
    for (final layer in shadow) {
      canvas.drawRRect(
        box.shift(layer.offset),
        Paint()
          ..color = layer.color
          ..maskFilter =
              MaskFilter.blur(BlurStyle.normal, layer.blurRadius / 2),
      );
    }
  }

  @override
  bool shouldRepaint(_ShadowPainter oldDelegate) =>
      oldDelegate.shadow != shadow || oldDelegate.radius != radius;
}

/// The mockups' inline `<svg>` icons, copied verbatim (24 × 24 viewBox, stroke only).
///
/// The Material equivalents sit on a different grid and carry a different stroke weight, which
/// shows up as a 1-2 px halo of wrong pixels around every icon; drawing the design's own paths
/// keeps them exact in both languages.
class _Icons {
  const _Icons._();

  /// `home.search` — 20 px, stroke 2.4.
  static const String search =
      '<circle cx="11" cy="11" r="7"/><path d="m20 20-4-4"/>';
  static const double searchStroke = 2.4;
  static const double searchSize = 20;

  /// `home.alerts` — 22 px bell, stroke 2.
  static const String bell =
      '<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21h4"/>';
  static const double bellStroke = 2;
  static const double bellSize = 22;

  /// `home.settings` — 22 px sliders, stroke 2.
  static const String sliders =
      '<path d="M4 7h10M18 7h2M4 17h4M12 17h8"/><circle cx="16" cy="7" r="2"/>'
      '<circle cx="10" cy="17" r="2"/>';
  static const double slidersStroke = 2;
  static const double slidersSize = 22;

  /// `home.filter` — 16 px funnel, stroke 2.2.
  static const String funnel = '<path d="M3 5h18l-7 8v6l-4 2v-8z"/>';
  static const double funnelStroke = 2.2;
  static const double funnelSize = 16;

  /// `home.locate` — 22 px crosshair, stroke 2.2.
  static const String locate = '<circle cx="12" cy="12" r="4"/>'
      '<path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>';
  static const double locateStroke = 2.2;
  static const double locateSize = 22;

  /// `home.route` — 18 px route, stroke 2.2.
  static const String route = '<circle cx="6" cy="19" r="2"/>'
      '<circle cx="18" cy="5" r="2"/>'
      '<path d="M8 19h8a3 3 0 0 0 0-6H8a3 3 0 0 1 0-6h8"/>';
  static const double routeStroke = 2.2;
  static const double routeSize = 18;

  /// `home.saved` — 18 px bookmark, stroke 2.2.
  static const String bookmark = '<path d="M6 3h12v18l-6-4-6 4z"/>';
  static const double bookmarkStroke = 2.2;
  static const double bookmarkSize = 18;

  /// Wrap a body in the mockup's `<svg width height viewBox="0 0 24 24" fill="none"
  /// stroke=… stroke-width=… stroke-linecap="round">` shell.
  static Widget paint(
    String body, {
    required double size,
    required double stroke,
    required Color colour,
  }) {
    final hex =
        '#${(colour.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" width="$size" height="$size" '
      'viewBox="0 0 24 24" fill="none" stroke="$hex" stroke-width="$stroke" '
      'stroke-linecap="round">$body</svg>',
      width: size,
      height: size,
    );
  }
}

// ---------------------------------------------------------------------------------
// The floating chrome.
// ---------------------------------------------------------------------------------

/// `flex:1;height:56px;border-radius:18px;padding:0 16px;gap:12px;font-size:15px`.
class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.hint, required this.onTap});

  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: _Shadow(
        shadow: Tokens.shadowFloat,
        radius: Tokens.r2xl,
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(Tokens.r2xl),
          ),
          child: Row(
            children: [
              _Icons.paint(
                _Icons.search,
                size: _Icons.searchSize,
                stroke: _Icons.searchStroke,
                colour: Tokens.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Label(
                  hint,
                  fontSize: 15,
                  weight: FontWeight.w400,
                  colour: Tokens.muted,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A `56 × 56` (or `52 × 52` for the locate button) white tile with a 22 px icon.
class _IconChip extends StatelessWidget {
  const _IconChip({
    required this.icon,
    required this.iconSize,
    required this.stroke,
    required this.semantic,
    this.onTap,
    this.badge = false,
    this.accent = false,
    this.size = 56,
  });

  final String icon;
  final double iconSize;
  final double stroke;
  final String semantic;
  final VoidCallback? onTap;
  final bool badge;
  final bool accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colour = accent ? Tokens.primary : Tokens.ink;
    return Semantics(
      label: semantic,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: _Shadow(
          shadow: Tokens.shadowFloat,
          radius: Tokens.r2xl,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(Tokens.r2xl),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                _Icons.paint(
                  icon,
                  size: iconSize,
                  stroke: stroke,
                  colour: colour,
                ),
                // `top:14px; inset-inline-end:15px; width:10px;height:10px; border:2px solid #fff`
                // — a 10 px dot plus its 2 px ring, i.e. a 14 px box.
                if (badge)
                  const PositionedDirectional(
                    top: 14,
                    end: 15,
                    child: _Badge(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: Tokens.danger,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
    );
  }
}

/// `border-radius:999px;padding:8px 14px;gap:14px;font-size:13px;font-weight:600`.
class _LegendPill extends StatelessWidget {
  const _LegendPill({
    required this.safe,
    required this.caution,
    required this.danger,
  });

  final String safe;
  final String caution;
  final String danger;

  @override
  Widget build(BuildContext context) {
    return _Shadow(
      shadow: Tokens.shadowChip,
      radius: Tokens.rPill,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Tokens.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LegendItem(colour: Tokens.safe, label: safe),
            const SizedBox(width: 14),
            _LegendItem(colour: Tokens.caution, label: caution),
            const SizedBox(width: 14),
            _LegendItem(colour: Tokens.danger, label: danger),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.colour, required this.label});

  final Color colour;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        _Label(
          label,
          fontSize: 13,
          weight: FontWeight.w600,
          colour: Tokens.ink,
        ),
      ],
    );
  }
}

/// `height:36px;border-radius:999px;padding:0 14px;gap:6px;font-size:13px`.
class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: _Shadow(
        shadow: Tokens.shadowChip,
        radius: Tokens.rPill,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(Tokens.rPill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Icons.paint(
                _Icons.funnel,
                size: _Icons.funnelSize,
                stroke: _Icons.funnelStroke,
                colour: Tokens.primary,
              ),
              const SizedBox(width: 6),
              _Label(
                label,
                fontSize: 13,
                weight: FontWeight.w600,
                colour: Tokens.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating "show route" pill on the map: draws the last planned route over the tiles.
class _RouteButton extends StatelessWidget {
  const _RouteButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: _Shadow(
          shadow: Tokens.shadowFloat,
          radius: Tokens.rPill,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: active ? Tokens.primary : Colors.white,
              borderRadius: BorderRadius.circular(Tokens.rPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Icons.paint(
                  _Icons.route,
                  size: _Icons.routeSize,
                  stroke: _Icons.routeStroke,
                  colour: active ? Colors.white : Tokens.primary,
                ),
                const SizedBox(width: 8),
                _Label(
                  label,
                  fontSize: 13,
                  weight: FontWeight.w700,
                  colour: active ? Colors.white : Tokens.ink,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `border-radius:28px;padding:18px;gap:16px` sheet with the area status, the CTA and the
/// two secondary tiles.
class _BottomCard extends StatelessWidget {
  const _BottomCard({
    required this.band,
    required this.headline,
    required this.detail,
    required this.areaNow,
    required this.cta,
    required this.route,
    required this.saved,
    required this.offline,
    required this.onStatusTap,
    required this.onCheck,
    required this.onRoute,
    required this.onSaved,
  });

  final String band;
  final String headline;
  final String detail;
  final String areaNow;
  final String cta;
  final String route;
  final String saved;
  final bool offline;
  final VoidCallback onStatusTap;
  final VoidCallback onCheck;
  final VoidCallback onRoute;
  final VoidCallback onSaved;

  @override
  Widget build(BuildContext context) {
    final tint = Tokens.bandTint(band);
    final ink = Tokens.bandInk(band);
    final dot = Tokens.bandColor(band);
    final headlineStyle = _run(
      context,
      fontSize: 18,
      weight: FontWeight.w700,
      colour: ink,
    );

    return _Shadow(
      shadow: Tokens.shadowSheet,
      radius: Tokens.rSheet,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Tokens.rSheet),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // `display:flex;align-items:center;gap:12px`
            Semantics(
              button: true,
              label: '$areaNow, $headline $detail',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onStatusTap,
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration:
                          BoxDecoration(color: tint, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration:
                            BoxDecoration(color: dot, shape: BoxShape.circle),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // `flex-direction:column;gap:2px`
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Label(
                            areaNow,
                            fontSize: 13,
                            weight: FontWeight.w400,
                            colour: Tokens.muted,
                          ),
                          const SizedBox(height: 2),
                          // `font-size:18px;font-weight:700` + the 15 px condition run after a `·`.
                          Transform.translate(
                            offset: Offset(0, _baselineShift(context, 18)),
                            child: Text.rich(
                              TextSpan(
                                text: headline,
                                style: headlineStyle,
                                children: [
                                  TextSpan(text: ' · ', style: headlineStyle),
                                  TextSpan(
                                    text: detail,
                                    style: _run(
                                      context,
                                      fontSize: 15,
                                      weight: FontWeight.w500,
                                      colour: Tokens.body,
                                    ),
                                  ),
                                ],
                              ),
                              textDirection: Directionality.of(context),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // `height:58px;border-radius:18px;font-weight:700;font-size:17px`
            Semantics(
              button: true,
              child: GestureDetector(
                onTap: onCheck,
                child: Container(
                  height: 58,
                  decoration: BoxDecoration(
                    color: Tokens.primary,
                    borderRadius: BorderRadius.circular(Tokens.r2xl),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Label(
                        cta,
                        fontSize: 17,
                        weight: FontWeight.w700,
                        colour: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _SecondaryTile(
                    icon: _Icons.route,
                    stroke: _Icons.routeStroke,
                    iconSize: _Icons.routeSize,
                    label: route,
                    onTap: onRoute,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SecondaryTile(
                    icon: _Icons.bookmark,
                    stroke: _Icons.bookmarkStroke,
                    iconSize: _Icons.bookmarkSize,
                    label: saved,
                    onTap: onSaved,
                  ),
                ),
              ],
            ),
            // Cached data is the only state the design has no block for; it is drawn only when
            // the map request actually failed and the sheet is showing stored cells.
            if (offline) ...[
              const SizedBox(height: 10),
              _Label(
                AppLocalizations.of(context).t('home.offline'),
                fontSize: 12,
                weight: FontWeight.w400,
                colour: Tokens.cautionInk,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// `flex:1;height:50px;border-radius:16px;gap:8px;font-weight:600;font-size:15px`.
class _SecondaryTile extends StatelessWidget {
  const _SecondaryTile({
    required this.icon,
    required this.stroke,
    required this.iconSize,
    required this.label,
    required this.onTap,
  });

  final String icon;
  final double stroke;
  final double iconSize;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: Tokens.primaryTint,
          borderRadius: BorderRadius.circular(Tokens.rXl),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Icons.paint(
              icon,
              size: iconSize,
              stroke: stroke,
              colour: Tokens.primary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: _Label(
                label,
                fontSize: 15,
                weight: FontWeight.w600,
                colour: Tokens.primary,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
