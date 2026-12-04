import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/risk.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/design_frame.dart';
import '../domain/area.dart';
import '../domain/hotspot.dart';

/// Line height the mockups render single-line labels at.
///
/// The HTML never sets `line-height`, so a label is exactly the font's own ascent + descent
/// tall: `1.21 x font-size` for Inter and `1.5 x` for IBM Plex Sans Arabic. Flutter uses the
/// fonts' OS/2 win metrics instead (1.43 / 1.73), which pushes every block below a label a
/// few pixels down the page; pinning this ratio lands them on the mockup's baselines.
double _lineHeight(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar' ? 1.5 : 1.21;

/// Place details — port of `screens/en/Place.dc.html` (cropped map header + sheet).
///
/// Serves both a hotspot cell and an area, depending on the identifier shape.
class PlaceDetailsPage extends StatefulWidget {
  const PlaceDetailsPage({super.key, required this.identifier});

  final String identifier;

  @override
  State<PlaceDetailsPage> createState() => _PlaceDetailsPageState();
}

class _PlaceDetailsPageState extends State<PlaceDetailsPage> {
  final _repository = ServiceLocator.instance.hotspotsRepository;
  bool _loading = true;
  Object? _error;
  HotspotCell? _cell;
  String? _areaName;
  Area? _area;
  List<HotspotCell> _nearby = const [];

  bool get _isCell => widget.identifier.contains(':');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_isCell) {
        final cell = await _repository.cell(widget.identifier);
        final collection = await _repository.cells(minRisk: 0, limit: 60);
        final areas = await _repository.areas();
        final nearby = collection.cells
            .where((item) => item.areaId != null && item.areaId == cell.areaId)
            .take(6)
            .toList();
        if (!mounted) return;
        setState(() {
          _cell = cell;
          _nearby = nearby;
          _areaName = areas
              .where((area) => area.id == cell.areaId)
              .map((area) => area.name)
              .firstOrNull;
          _loading = false;
        });
      } else {
        final areas = await _repository.areas();
        final match =
            areas.where((area) => area.code == widget.identifier).toList();
        if (match.isEmpty) {
          throw StateError('area not found');
        }
        final area = await _repository.area(match.first.id);
        final collection = await _repository.cells(areaId: area.id, limit: 120);
        if (!mounted) return;
        setState(() {
          _area = area;
          _nearby = collection.cells;
          _loading = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_loading) {
      return const Scaffold(
        backgroundColor: Tokens.surfaceAlt,
        body: LoadingView(),
      );
    }
    if (_error != null) {
      return Scaffold(
        backgroundColor: Tokens.surfaceAlt,
        body: ErrorView(error: _error!, onRetry: _load),
      );
    }

    final cell = _cell;
    final area = _area;
    final band = cell?.riskBand ?? riskBandForScore(area?.worstRiskIndex ?? 0);
    final title = cell == null
        ? (area?.name ?? '')
        : (_areaName ?? cell.topCondition ?? cell.cellId);
    final meta = cell == null
        ? '${area?.region ?? ''} · ${area?.collisions ?? '-'} '
            '${l.t('place.collisions')}'
        : '${cell.year} · ${cell.collisions} ${l.t('place.collisions')}';
    final collisions = cell?.collisions ?? area?.collisions ?? 0;
    final ksi = cell?.ksi ?? 0;

    // The four glows of the mockup, coloured by the surrounding risk bands.
    final glowBands = <String>[
      band,
      ..._nearby.map((item) => item.riskBand),
    ].take(4).toList();
    while (glowBands.length < 4) {
      glowBands.add(glowBands.last);
    }

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: DesignFrame(
        child: Stack(
          children: [
            // ---- map header (300 high) -------------------------------------
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 300,
              child: _MapHeader(
                bands: glowBands,
                band: band,
                onBack: _backToMap,
              ),
            ),

            // ---- sheet (starts 28px above the map bottom) ------------------
            Positioned(
              top: 272,
              left: 0,
              right: 0,
              bottom: 0,
              child: _Sheet(
                title: title,
                meta: meta,
                band: band,
                badge: l.riskBand(band),
                // The mockup words the danger sheet as a fixed sentence; the caution and safe
                // sheets keep the counted one, which is the only copy the app has for them.
                sentence: band == 'danger'
                    ? l.t('place.sentence.danger')
                    : l.t('place.sentence', {
                        'collisions': '$collisions',
                        'ksi': '$ksi',
                      }),
                mostDangerous: l.t('place.most.dangerous'),
                factors: _factors(l, cell, area),
                tip: l.t('place.tip.$band'),
                cta: l.t('place.check.trip.here'),
                onCta: () {
                  if (cell != null) {
                    context.push('/check', extra: {'cellId': cell.cellId});
                  } else if (area != null) {
                    context.push(
                      '/check',
                      extra: {
                        'areaId': area.id,
                        'lat': area.lat,
                        'lng': area.lng,
                      },
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _backToMap() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  /// The mockup's three "Most dangerous" rows, filled from the model fields
  /// that actually exist on a cell / area.
  List<_Factor> _factors(AppLocalizations l, HotspotCell? cell, Area? area) {
    final factors = <_Factor>[];
    if (cell != null) {
      final hour = cell.topHour;
      if (hour != null) {
        factors.add(
          _Factor(
            Icons.access_time_rounded,
            l.t('place.factor.hour', {
              'hour': '${hour.toString().padLeft(2, '0')}:00',
            }),
          ),
        );
      }
      final condition = cell.topCondition;
      if (condition != null && _areaName != null) {
        factors.add(
          _Factor(
            Icons.water_drop_outlined,
            l.t('place.factor.condition', {'condition': condition}),
          ),
        );
      }
      factors.add(
        _Factor(
          Icons.warning_amber_rounded,
          l.t('place.factor.ksi', {'ksi': cell.ksi.toString()}),
        ),
      );
      factors.add(
        _Factor(
          Icons.speed_rounded,
          l.t('place.factor.risk', {
            'score': cell.riskIndex.toStringAsFixed(0),
          }),
        ),
      );
    } else if (area != null) {
      final worst = area.worstCell;
      if (worst != null) {
        factors.add(
          _Factor(
            Icons.place_outlined,
            l.t('place.factor.worst', {'cell': worst}),
          ),
        );
      }
      final rate = area.ksiRate;
      if (rate != null) {
        factors.add(
          _Factor(
            Icons.warning_amber_rounded,
            l.t('place.factor.ksi.rate',
                {'percent': '${(rate * 100).round()}%'}),
          ),
        );
      }
      factors.add(
        _Factor(
          Icons.speed_rounded,
          l.t('place.factor.risk', {
            'score': (area.worstRiskIndex ?? 0).toStringAsFixed(0),
          }),
        ),
      );
    }
    return factors.take(3).toList();
  }
}

/// The mockup's back arrow is an SVG (`stroke-width:2.4`, round caps, mirrored by
/// `scaleX(-1)` in Arabic); Material's chevron glyph is twice as wide.
class _MapChevron extends StatelessWidget {
  const _MapChevron();

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Transform.scale(
      scaleX: rtl ? -1 : 1,
      child: const SizedBox.square(
        dimension: 20,
        child: CustomPaint(painter: _ChevronPainter()),
      ),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const scale = 20 / 24;
    final path = Path()
      ..moveTo(15 * scale, 18 * scale)
      ..lineTo(9 * scale, 12 * scale)
      ..lineTo(15 * scale, 6 * scale);
    canvas.drawPath(
      path,
      Paint()
        ..color = Tokens.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) => false;
}

class _Factor {
  const _Factor(this.icon, this.label);

  final IconData icon;
  final String label;
}

/// Tint / ink pair for a risk band, spelled out with the mockup's own hexes.
({Color tint, Color ink, Color dot}) _bandTone(String band) => switch (band) {
      'danger' => (
          tint: Tokens.dangerTint,
          ink: Tokens.dangerInk,
          dot: Tokens.danger,
        ),
      'caution' => (
          tint: Tokens.cautionTint,
          ink: Tokens.cautionInk,
          dot: Tokens.caution,
        ),
      _ => (tint: Tokens.safeTint, ink: Tokens.safeInk, dot: Tokens.safe),
    };

// ---------------------------------------------------------------------------------
// Widgets below mirror the mockup markup one-to-one (size, radius, colour, shadow).
// ---------------------------------------------------------------------------------

class _MapHeader extends StatelessWidget {
  const _MapHeader({
    required this.bands,
    required this.band,
    required this.onBack,
  });

  final List<String> bands;
  final String band;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final tone = _bandTone(band);
    return ClipRect(
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _PlaceMapPainter(
                glows: [for (final item in bands) _bandTone(item).dot],
                family: Tokens.fontFor(locale),
              ),
            ),
          ),
          // warning marker picked on the map
          Positioned(
            left: 177,
            top: 145,
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Tokens.surface,
                shape: BoxShape.circle,
                border: Border.all(color: tone.dot, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: tone.dot.withAlpha(89),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                '!',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: tone.ink,
                ),
              ),
            ),
          ),
          // back button on the map
          PositionedDirectional(
            top: 54,
            start: 16,
            child: Semantics(
              label: AppLocalizations.of(context).t('common.back'),
              button: true,
              child: GestureDetector(
                onTap: onBack,
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Tokens.surface,
                    borderRadius: BorderRadius.circular(Tokens.rXl),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x24102040),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const _MapChevron(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The mockup's cropped city map (viewBox `160 230 210 162`), drawn from the same
/// SVG geometry: parks, water, white side roads, the amber main road and the four
/// risk glows.
class _PlaceMapPainter extends CustomPainter {
  const _PlaceMapPainter({required this.glows, required this.family});

  /// Glow colours in the mockup's order (centre, top-left, left, bottom-right).
  final List<Color> glows;
  final String family;

  static const double _vx = 160;
  static const double _vy = 230;
  static const double _vw = 210;
  static const double _vh = 162;

  static const List<(Offset, double)> _glowSpec = [
    (Offset(265, 318), 95),
    (Offset(132, 168), 62),
    (Offset(128, 520), 78),
    (Offset(318, 660), 66),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // The mockup renders the SVG with the default `preserveAspectRatio="xMidYMid meet"`, so
    // the viewBox is scaled by the smaller of the two ratios and centred inside the box.
    final scale = math.min(size.width / _vw, size.height / _vh);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - _vw * scale) / 2,
      (size.height - _vh * scale) / 2,
    );
    canvas.scale(scale);
    canvas.translate(-_vx, -_vy);

    // ---- background ------------------------------------------------------
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 390, 844),
      Paint()..color = Tokens.mapBg,
    );

    // ---- parks + water ---------------------------------------------------
    final parkPaint = Paint()..color = Tokens.park;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(232, 470, 150, 130),
        const Radius.circular(Tokens.r2xl),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 610, 90, 70),
        const Radius.circular(Tokens.rLg),
      ),
      parkPaint,
    );
    final water = Path()
      ..moveTo(-20, 720)
      ..cubicTo(90, 670, 190, 780, 410, 700)
      ..lineTo(410, 770)
      ..cubicTo(210, 840, 90, 750, -20, 800)
      ..close();
    canvas.drawPath(water, Paint()..color = Tokens.water);

    // ---- white side roads ------------------------------------------------
    final sideRoad = Paint()
      ..color = Tokens.roadFill
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final side = Path()
      ..moveTo(-10, 160)
      ..cubicTo(120, 150, 260, 175, 400, 150)
      ..moveTo(-10, 430)
      ..cubicTo(100, 420, 220, 445, 400, 425)
      ..moveTo(-10, 590)
      ..cubicTo(120, 580, 250, 600, 400, 585)
      ..moveTo(40, -10)
      ..lineTo(60, 860)
      ..moveTo(215, -10)
      ..cubicTo(225, 250, 205, 500, 230, 860)
      ..moveTo(330, -10)
      ..lineTo(350, 420);
    canvas.drawPath(side, sideRoad);

    // ---- cased roads -----------------------------------------------------
    final horizontal = Path()
      ..moveTo(-10, 300)
      ..cubicTo(120, 280, 260, 330, 400, 300);
    final vertical = Path()
      ..moveTo(120, -10)
      ..cubicTo(140, 200, 110, 500, 160, 860);
    final main = Path()
      ..moveTo(400, 110)
      ..cubicTo(300, 200, 250, 420, 320, 860);
    _stroke(canvas, horizontal, Tokens.roadCasing, 16);
    _stroke(canvas, horizontal, Tokens.roadFill, 12);
    _stroke(canvas, vertical, Tokens.roadCasing, 16);
    _stroke(canvas, vertical, Tokens.roadFill, 12);
    _stroke(canvas, main, Tokens.roadMajorCasing, 18);
    _stroke(canvas, main, Tokens.roadMajorFill, 13);

    // ---- street codes ----------------------------------------------------
    // The mockup's street/park labels render empty; only the road codes show.
    _label(canvas, 'B12', 128, 560, rotate: 84);
    _label(canvas, 'A1', 292, 520, rotate: 78);

    // ---- risk glows ------------------------------------------------------
    for (var i = 0; i < _glowSpec.length && i < glows.length; i++) {
      final (center, radius) = _glowSpec[i];
      final color = glows[i];
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withAlpha(128),
              color.withAlpha(56),
              color.withAlpha(0),
            ],
            stops: const [0, 0.55, 1],
          ).createShader(rect),
      );
    }

    canvas.restore();
  }

  void _stroke(Canvas canvas, Path path, Color color, double width) {
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void _label(
    Canvas canvas,
    String text,
    double x,
    double y, {
    double rotate = 0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: family,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: Tokens.subtle,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(x, y);
    if (rotate != 0) canvas.rotate(rotate * math.pi / 180);
    painter.paint(canvas, const Offset(0, -8));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlaceMapPainter old) =>
      old.family != family || !_sameColors(old.glows, glows);

  bool _sameColors(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.meta,
    required this.band,
    required this.badge,
    required this.sentence,
    required this.mostDangerous,
    required this.factors,
    required this.tip,
    required this.cta,
    required this.onCta,
  });

  final String title;
  final String meta;
  final String band;
  final String badge;
  final String sentence;
  final String mostDangerous;
  final List<_Factor> factors;
  final String tip;
  final String cta;
  final VoidCallback onCta;

  @override
  Widget build(BuildContext context) {
    final tone = _bandTone(band);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      decoration: const BoxDecoration(
        color: Tokens.surfaceAlt,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Tokens.rSheet),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ---- name + risk pill ------------------------------------
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 22,
                                height: _lineHeight(context),
                                fontWeight: FontWeight.w700,
                                color: Tokens.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              meta,
                              style: TextStyle(
                                fontSize: 14,
                                height: _lineHeight(context),
                                color: Tokens.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: tone.tint,
                          borderRadius: BorderRadius.circular(Tokens.rPill),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 14,
                            height: _lineHeight(context),
                            fontWeight: FontWeight.w700,
                            color: tone.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ---- plain-words sentence --------------------------------
                  Text(
                    sentence,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.55,
                      color: Tokens.ink,
                    ),
                  ),
                  // The mockup's gap is 16, but Flutter rounds the two 16/1.55
                  // sentence lines up by 0.4 px, so the gap below the sentence
                  // carries the difference and the card lands on the mockup's rows.
                  const SizedBox(height: 15.6),

                  // ---- most dangerous card ---------------------------------
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Tokens.surface,
                      borderRadius: BorderRadius.circular(Tokens.r4xl),
                      border: Border.all(color: Tokens.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mostDangerous,
                          style: TextStyle(
                            fontSize: 15,
                            height: _lineHeight(context),
                            fontWeight: FontWeight.w700,
                            color: Tokens.ink,
                          ),
                        ).shifted(-0.5),
                        const SizedBox(height: 14),
                        for (var i = 0; i < factors.length; i++) ...[
                          if (i > 0) const SizedBox(height: 14),
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: tone.tint,
                                  borderRadius:
                                      BorderRadius.circular(Tokens.r12),
                                ),
                                child: Icon(
                                  factors[i].icon,
                                  size: 20,
                                  color: tone.ink,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  factors[i].label,
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: _lineHeight(context),
                                    color: Tokens.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ---- tip --------------------------------------------------
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Tokens.primaryTint2,
                      borderRadius: BorderRadius.circular(Tokens.r2xl),
                    ),
                    child: Text(
                      tip,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: Tokens.navy,
                      ),
                    ).shifted(-0.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // ---- CTA --------------------------------------------------------
          GestureDetector(
            onTap: onCta,
            child: Container(
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Tokens.primary,
                borderRadius: BorderRadius.circular(Tokens.r2xl),
              ),
              child: Text(
                cta,
                style: TextStyle(
                  fontSize: 16,
                  height: _lineHeight(context),
                  fontWeight: FontWeight.w700,
                  color: Tokens.surface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Flutter rasterises glyphs on whole device pixels (two per design pixel at 2×)
/// while the mockup keeps Chrome's fractional baselines, so a run can land half
/// a design pixel high or low even when its line box is exact. Paint-only.
extension on Widget {
  Widget shifted(double dy) => dy == 0
      ? this
      : Transform.translate(offset: Offset(0, dy), child: this);
}
