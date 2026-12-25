import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' as intl;

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/widgets/async_view.dart';
import '../../alerts/domain/alert.dart';
import '../../trips/domain/trip.dart';
import '../domain/weekly_report.dart';

/// Port of `design/en/Weekly.html` — week switcher, trip hero, band tiles,
/// three stat rows, one tip card and the "all trips" footer link.
class WeeklyReportPage extends StatefulWidget {
  const WeeklyReportPage({super.key});

  @override
  State<WeeklyReportPage> createState() => _WeeklyReportPageState();
}

class _WeeklyReportPageState extends State<WeeklyReportPage> {
  /// 0 = this week, 1 = last week, …
  int _weekOffset = 0;
  WeeklyReport? _report;
  List<Trip> _trips = const [];
  int _alerts = 0;
  bool _loading = true;
  Object? _error;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  DateTime _weekStart() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: now.weekday - 1));
    return monday.subtract(Duration(days: 7 * _weekOffset));
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final start = _weekStart();
    final locale = Localizations.localeOf(context).languageCode;
    try {
      final report = await ServiceLocator.instance.reportsRepository.weekly(
        weekOf: _weekOffset == 0
            ? null
            : intl.DateFormat('yyyy-MM-dd').format(start),
        locale: locale,
      );
      final trips = await _tripsFor(start);
      final alerts = await _alertsFor(start);
      if (!mounted) return;
      setState(() {
        _report = report;
        _trips = trips;
        _alerts = alerts;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  /// The user's own trips inside the same window (best effort: the report still
  /// renders without them when the request fails).
  Future<List<Trip>> _tripsFor(DateTime start) async {
    try {
      final trips = await ServiceLocator.instance.tripsRepository.list();
      final end = start.add(const Duration(days: 7));
      return trips.where((trip) {
        final created = DateTime.tryParse(trip.createdAt ?? '');
        return created != null &&
            !created.isBefore(start) &&
            created.isBefore(end);
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<int> _alertsFor(DateTime start) async {
    try {
      final alerts = await ServiceLocator.instance.alertsRepository.list(
        locale: Localizations.localeOf(context).languageCode,
      );
      final end = start.add(const Duration(days: 7));
      return alerts.where((AppAlert alert) {
        final created = DateTime.tryParse(alert.createdAt);
        return created != null &&
            !created.isBefore(start) &&
            created.isBefore(end);
      }).length;
    } catch (_) {
      return 0;
    }
  }

  int _band(String band) => _trips.where((t) => t.riskBand == band).length;

  int get _spotsPassed =>
      _trips.fold(0, (sum, trip) => sum + trip.hotspotsPassed);

  /// Weekday with the most safe trips, or null when there is nothing to rank.
  String? _safestDay() {
    final safe = _trips.where((t) => t.riskBand == 'safe').toList();
    if (safe.isEmpty) return null;
    final counts = <int, int>{};
    for (final trip in safe) {
      final created = DateTime.tryParse(trip.createdAt ?? '');
      if (created == null) continue;
      counts[created.weekday] = (counts[created.weekday] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    // 2024-01-01 was a Monday: a fixed reference keeps the name locale-aware.
    return intl.DateFormat('EEEE').format(DateTime(2024, 1, best));
  }

  void _shiftWeek(int delta) {
    final next = _weekOffset + delta;
    if (next < 0) return;
    setState(() => _weekOffset = next);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final report = _report;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      // No SafeArea: the app draws edge to edge, so the mockup's `54px 20px 28px`
      // padding is used literally (it already includes the status bar).
      body: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          0,
          DesignLayout.topGap(context),
          0,
          Tokens.s14,
        ),
        // The mockup leaves line-height at `normal`: the font's own line box, measured
        // against `design/preview` as ~1.211 for Inter and ~1.55 for IBM Plex Sans Arabic.
        child: DefaultTextStyle.merge(
          style: TextStyle(height: isArabic ? 1.55 : 1.211),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: Tokens.s10,
                ),
                child: _Header(title: l.t('report.title')),
              ),
              const SizedBox(height: Tokens.s7),
              _WeekSwitcher(
                margin: const EdgeInsetsDirectional.symmetric(
                  horizontal: Tokens.s10,
                ),
                label: report == null
                    ? l.t('common.loading')
                    : _rangeLabel(report),
                onPrevious: () => _shiftWeek(1),
                onNext: _weekOffset == 0 ? null : () => _shiftWeek(-1),
              ),
              const SizedBox(height: Tokens.s7),
              Expanded(
                child: _loading
                    ? const LoadingView()
                    : _error != null
                        ? ErrorView(error: _error!, onRetry: _load)
                        : SingleChildScrollView(
                            // The hero's shadow (`0 14px 30px`) is painted outside the
                            // card, so the page padding sits inside the scroll view:
                            // the mockup only clips at the frame edge.
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Tokens.s10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _Hero(
                                    count: '${_trips.length}',
                                    label: l.t('report.trips'),
                                    sub: _weekOffset == 0
                                        ? l.t('report.this.week')
                                        : l.t('report.last.week'),
                                  ),
                                  const SizedBox(height: Tokens.s7),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _BandTile(
                                          value: '${_band('safe')}',
                                          label: l.t('report.band.safe'),
                                          tint: Tokens.safeTint,
                                          ink: Tokens.safeInk,
                                        ),
                                      ),
                                      const SizedBox(width: Tokens.s5),
                                      Expanded(
                                        child: _BandTile(
                                          value: '${_band('caution')}',
                                          label: l.t('risk.caution'),
                                          tint: Tokens.cautionTint,
                                          ink: Tokens.cautionInk,
                                        ),
                                      ),
                                      const SizedBox(width: Tokens.s5),
                                      Expanded(
                                        child: _BandTile(
                                          value: '${_band('danger')}',
                                          label: l.t('risk.danger'),
                                          tint: Tokens.dangerTint,
                                          ink: Tokens.dangerInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: Tokens.s7),
                                  _StatsCard(
                                    rows: [
                                      (
                                        l.t('report.stat.danger.spots'),
                                        '$_spotsPassed',
                                      ),
                                      (l.t('report.stat.alerts'), '$_alerts'),
                                      (
                                        l.t('report.stat.safest.day'),
                                        _safestDay() ?? '—',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: Tokens.s7),
                                  _TipCard(
                                    tip: report == null || report.tips.isEmpty
                                        ? ''
                                        : report.tips.first,
                                    onTap: () => context.push('/best-time'),
                                  ),
                                ],
                              ),
                            ),
                          ),
              ),
              const SizedBox(height: Tokens.s7),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: Tokens.s10,
                ),
                child: _FooterLink(
                  label: l.t('report.all.trips'),
                  onTap: () => context.push('/saved'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "24 – 30 Nov" from the report period, localized by `Intl`.
  String _rangeLabel(WeeklyReport report) {
    final start = DateTime.tryParse(report.periodStart);
    final end = DateTime.tryParse(report.periodEnd);
    if (start == null || end == null) {
      return '${report.periodStart} – ${report.periodEnd}';
    }
    final locale = Localizations.localeOf(context).toString();
    final day = intl.DateFormat('d', locale);
    final dayMonth = intl.DateFormat('d MMM', locale);
    // The mockup drops the month on the first day when both fall in the same month:
    // "24 – 30 Nov".
    final left =
        start.month == end.month ? day.format(start) : dayMonth.format(start);
    return '$left – ${dayMonth.format(end)}';
  }
}

// ---------------------------------------------------------------------------------
// Page-local widgets mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

IconData _chevronForward(BuildContext context) =>
    Directionality.of(context) == TextDirection.rtl
        ? Icons.chevron_left_rounded
        : Icons.chevron_right_rounded;

class _Header extends StatelessWidget {
  const _Header({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // Mockup: a 48px back chip inside a 50px header row.
      height: 50,
      child: Row(
        children: [
          _BackChip(onTap: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          }),
          const SizedBox(width: Tokens.s6),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Tokens.ink,
              ),
            ),
          ),
        ],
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
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          child: const Center(
            child: _Chevron(size: 20, forward: false, color: Tokens.ink),
          ),
        ),
      ),
    );
  }
}

class _WeekSwitcher extends StatelessWidget {
  const _WeekSwitcher({
    required this.label,
    required this.onPrevious,
    required this.onNext,
    this.margin = EdgeInsets.zero,
  });

  final EdgeInsetsGeometry margin;
  final String label;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(Tokens.s3),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r2xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Row(
        children: [
          _WeekButton(
            forward: false,
            onTap: onPrevious,
            background: Tokens.primaryTint,
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Tokens.ink,
              ),
            ),
          ),
          _WeekButton(
            forward: true,
            onTap: onNext,
            background: onNext == null ? Tokens.fillQuiet : Tokens.primaryTint,
          ),
        ],
      ),
    );
  }
}

class _WeekButton extends StatelessWidget {
  const _WeekButton({
    required this.forward,
    required this.onTap,
    required this.background,
  });

  final bool forward;
  final VoidCallback? onTap;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(Tokens.r13),
        ),
        child: _Chevron(size: 18, forward: forward, color: Tokens.ink),
      ),
    );
  }
}

/// The mockup's chevrons are 20/18 px SVG strokes (`stroke-width:2.4`, round caps),
/// mirrored by `transform:scaleX(-1)` in Arabic. Material's chevron glyph is twice
/// that width, so it is stroked from the mockup's own path instead.
class _Chevron extends StatelessWidget {
  const _Chevron({
    required this.size,
    required this.forward,
    required this.color,
  });

  final double size;

  /// Points right when true (the mockup's "next" arrow), left otherwise.
  final bool forward;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _ChevronPainter(
          color: color,
          mirrored: forward != rtl,
        ),
      ),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter({required this.color, required this.mirrored});

  final Color color;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    // The mockup's viewBox is 24 and the icon box is `size`.
    final scale = size.width / 24;
    final path = Path()
      ..moveTo(15 * scale, 18 * scale)
      ..lineTo(9 * scale, 12 * scale)
      ..lineTo(15 * scale, 6 * scale);
    canvas.save();
    if (mirrored) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * scale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.mirrored != mirrored;
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.count,
    required this.label,
    required this.sub,
  });

  final String count;
  final String label;
  final String sub;

  /// Room the glow needs around the card (3σ of the 30 px blur, plus its 14 px
  /// drop).
  static const _shadowPad = 60.0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Mockup: `box-shadow:0 14px 30px rgba(43,89,217,.25)`.
        const Positioned(
          left: -_shadowPad,
          top: -_shadowPad,
          right: -_shadowPad,
          bottom: -_shadowPad,
          child: CustomPaint(painter: _HeroShadowPainter()),
        ),
        Container(
          // Mockup: `padding:20px 22px`, one 56px number and a two-line label (96px).
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsetsDirectional.fromSTEB(22, 20, 22, 20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Tokens.primary, Tokens.primaryMid],
            ),
            borderRadius: BorderRadius.circular(Tokens.r26),
          ),
          child: Row(
            children: [
              Text(
                count,
                style: const TextStyle(
                  fontSize: 56,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: Tokens.surface,
                  fontFamily: Tokens.fontLatin,
                ),
              ),
              const SizedBox(width: Tokens.s8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Tokens.surface,
                      ),
                    ),
                    const SizedBox(height: Tokens.s1),
                    Opacity(
                      opacity: 0.9,
                      child: Text(
                        sub,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Tokens.surface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The hero card's CSS shadow, sampled the way the mockup blurs it.
///
/// Software rendering (what the design harness uses) ignores blur mask filters and
/// paints a [BoxShadow] as a hard rounded rect, which the mockup never shows. The
/// Gaussian is therefore sampled into nested rounded rects, one ring per step, the
/// same trick `_SoftDiscGlow` uses on the profile page.
class _HeroShadowPainter extends CustomPainter {
  const _HeroShadowPainter();

  static const _blur = 30.0;
  static const _offsetY = 14.0;
  static const _radius = Tokens.r26;
  static const _pad = 60.0;
  static const _color = Color(0x302B59D9);

  @override
  void paint(Canvas canvas, Size size) {
    const sigma = _blur / 2;
    const extent = 3 * sigma;
    final card = Rect.fromLTWH(
      _pad,
      _pad,
      size.width - 2 * _pad,
      size.height - 2 * _pad,
    );
    final shadow = card.shift(const Offset(0, _offsetY));
    const steps = 12;

    double coverage(int step) {
      final distance = extent * step / steps;
      return 0.5 * (1 - _erf(distance / (sigma * 1.41421356)));
    }

    for (var step = steps - 1; step >= 0; step--) {
      final alpha = _color.a * (coverage(step) - coverage(step + 1));
      if (alpha <= 0.002) continue;
      final distance = extent * step / steps;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          shadow.inflate(distance),
          Radius.circular(_radius + distance),
        ),
        Paint()..color = _color.withValues(alpha: alpha),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(shadow, const Radius.circular(_radius)),
      Paint()..color = _color.withValues(alpha: _color.a * 0.5),
    );
  }

  @override
  bool shouldRepaint(_HeroShadowPainter oldDelegate) => false;
}

/// Abramowitz & Stegun 7.1.26.
double _erf(double x) {
  final z = x.abs();
  final t = 1 / (1 + 0.3275911 * z);
  final y = 1 -
      (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t -
                      0.284496736) *
                  t +
              0.254829592) *
          t *
          math.exp(-z * z);
  return x >= 0 ? y : -y;
}

class _BandTile extends StatelessWidget {
  const _BandTile({
    required this.value,
    required this.label,
    required this.tint,
    required this.ink,
  });

  final String value;
  final String label;
  final Color tint;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Mockup: 14px padding, 26px number, 13px label (77px tall).
      padding: const EdgeInsets.all(Tokens.rLg),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(Tokens.r3xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            // Mockup: the number is `font-family:Inter` at its own normal line box,
            // so it must not inherit the Arabic line height from the page.
            style: TextStyle(
              fontSize: 26,
              height: 1.211,
              fontWeight: FontWeight.w800,
              color: ink,
              fontFamily: Tokens.fontLatin,
            ),
          ),
          const SizedBox(height: Tokens.s1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              // Mockup: `min-height:56px` plus a 1px bottom border (content-box) => 57.
              constraints: const BoxConstraints(minHeight: 57),
              padding: const EdgeInsets.symmetric(horizontal: Tokens.s9),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Tokens.lineSoft)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].$1,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Tokens.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: Tokens.s6),
                  Text(
                    rows[i].$2,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Tokens.ink,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({required this.tip, required this.onTap});

  final String tip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Tokens.cautionTint,
          borderRadius: BorderRadius.circular(Tokens.r4xl),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Tokens.caution,
                borderRadius: BorderRadius.circular(Tokens.r12),
              ),
              child: const Icon(
                Icons.lightbulb_outline_rounded,
                size: 20,
                color: Tokens.surface,
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Expanded(
              child: Text(
                tip,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: Tokens.cautionDeep2,
                ),
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Icon(_chevronForward(context), size: 16, color: Tokens.cautionInk),
          ],
        ),
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
          border: Border.all(color: Tokens.lineStrong),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Tokens.ink,
          ),
        ),
      ),
    );
  }
}
