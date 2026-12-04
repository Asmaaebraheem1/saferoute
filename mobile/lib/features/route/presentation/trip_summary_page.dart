import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../trips/domain/trip.dart';

/// The mockups leave `line-height` at `normal`: 1.21 for Inter, ~1.45 for IBM Plex Sans
/// Arabic. Flutter inherits 1.45 from `bodyMedium`, which makes every Latin line ~20 %
/// taller than the design and pushes each block below it further down the page.
double _designLineHeight(bool isArabic) => isArabic ? 1.5 : 1.21;

/// Port of `design/en/TripSummary.html` — arrival hero, stat cards, trip log.
class TripSummaryPage extends StatefulWidget {
  const TripSummaryPage({super.key, this.tripId, this.plan, this.selected});

  final int? tripId;
  final TripPlan? plan;
  final RouteOption? selected;

  @override
  State<TripSummaryPage> createState() => _TripSummaryPageState();
}

class _TripSummaryPageState extends State<TripSummaryPage> {
  TripSummary? _summary;
  bool _loading = false;
  Object? _error;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.tripId != null) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final locale = Localizations.localeOf(context).languageCode;
      final summary = await ServiceLocator.instance.tripsRepository.summary(
        widget.tripId!,
        locale: locale,
      );
      if (!mounted) return;
      setState(() {
        _summary = summary;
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

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    // `/summary` normally receives the driven route; opened from a trip id alone (saved
    // trips, deep link) fall back to the planned route so the log and duration are not empty.
    final route = widget.selected ?? widget.plan?.safest;
    final band = _summary?.riskBand ?? route?.riskBand ?? 'safe';
    final hotspots = _summary?.hotspotsPassed ?? route?.hotspots.length ?? 0;
    final duration = route?.durationMin ?? 0;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Tokens.safeTint, Tokens.surfaceAlt],
            stops: [0, 0.42],
          ),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(height: _designLineHeight(isArabic)),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                Tokens.s10,
                DesignLayout.topGap(context) + 18,
                Tokens.s10,
                Tokens.s14,
              ),
              child: _loading
                  ? const LoadingView()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // ---- arrival hero ------------------------
                                _ArrivalHero(
                                  title: l.t('summary.arrived'),
                                  trip: [
                                    l.t('route.from'),
                                    formatDuration(duration.toDouble()),
                                  ].join(' · '),
                                ),
                                const SizedBox(height: Tokens.s10),

                                // ---- stats ------------------------------
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StatCard(
                                        value: '$hotspots',
                                        label: l.t('summary.stat.spots'),
                                        ink: Tokens.ink,
                                      ),
                                    ),
                                    const SizedBox(width: Tokens.s5),
                                    Expanded(
                                      child: _StatCard(
                                        value: (_summary?.savedMinutes ?? 0)
                                            .toStringAsFixed(0),
                                        label: l.t('summary.stat.saved'),
                                        ink: Tokens.ink,
                                      ),
                                    ),
                                    const SizedBox(width: Tokens.s5),
                                    Expanded(
                                      child: _StatCard(
                                        value: l.riskBand(band),
                                        label: l.t('summary.stat.trip'),
                                        ink: Tokens.safeInk,
                                      ),
                                    ),
                                  ],
                                ),
                                // The mockup's `gap:20px`. The stat cards above land on
                                // whole pixels from Flutter's line boxes, one pixel lower than
                                // the mockup's fractional 59.66 px content box, so the gap gives
                                // that pixel back and the log starts on the mockup's row.
                                const SizedBox(height: Tokens.s10 - 1),

                                // ---- trip log ---------------------------
                                if (route != null &&
                                    route.hotspots.isNotEmpty) ...[
                                  _TripLog(
                                    rows: route.hotspots
                                        .take(4)
                                        .map(
                                          (id) => _LogRow(
                                            id: id,
                                            band: band,
                                            meta: l.t('summary.log.meta'),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                  const SizedBox(height: Tokens.s10),
                                ],

                                // ---- note -------------------------------
                                Container(
                                  padding: const EdgeInsetsDirectional.fromSTEB(
                                    Tokens.s8,
                                    Tokens.s7,
                                    Tokens.s8,
                                    Tokens.s7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Tokens.primaryTint2,
                                    borderRadius: BorderRadius.circular(
                                      Tokens.r2xl,
                                    ),
                                  ),
                                  child: Text(
                                    (_summary?.headline.isNotEmpty ?? false)
                                        ? _summary!.headline
                                        : l.t('summary.note'),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.5,
                                      color: Tokens.navy,
                                    ),
                                  ),
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: Tokens.s5),
                                  ErrorView(error: _error!, onRetry: _load),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: Tokens.s10),

                        // ---- save + done -------------------------------
                        Row(
                          children: [
                            Expanded(
                              child: _GhostButton(
                                label: l.t('summary.save'),
                                onTap: () => context.go('/saved'),
                              ),
                            ),
                            const SizedBox(width: Tokens.s5),
                            Expanded(
                              child: _PrimaryButton(
                                label: l.t('common.done'),
                                onTap: () => context.go('/home'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------
// Page-local widgets mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

class _ArrivalHero extends StatelessWidget {
  const _ArrivalHero({required this.title, required this.trip});

  final String title;
  final String trip;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Column(
      children: [
        // `box-shadow:0 14px 30px rgba(48,164,108,.28)`. A `BoxShadow` loses its blur under
        // `flutter_test` (`debugDisableShadows` swaps the gradient for a hard silhouette, which
        // shows as a flat green disc under the badge), so the mockup's CSS blur — radius 30, i.e.
        // a 15 px sigma — is painted by hand with a `MaskFilter`, which is not affected.
        CustomPaint(
          painter: _ArrivalGlowPainter(color: Tokens.safe.withAlpha(71)),
          child: Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Tokens.safe,
              shape: BoxShape.circle,
            ),
            // The mockup draws a 2.6 px round-capped tick on a 24 unit grid in a 40 px box;
            // Material's tick is a filled shape with a different weight, so it is drawn here.
            child: const CustomPaint(
              size: Size.square(40),
              painter: _ArrivalTickPainter(color: Tokens.surface),
            ),
          ),
        ),
        const SizedBox(height: Tokens.s6),
        // The hero is a stack of three fixed lines in the mockup (26 px title over a 15 px
        // trip line, `line-height:normal` -> 31.46 / 18.15 px). Flutter rounds every line box to
        // a whole pixel (31 / 18), which lifts the whole page by a pixel, so the lines are given
        // the mockup's heights and their text is aligned to the top.
        SizedBox(
          height: isArabic ? 39 : 31.5,
          child: Align(
            alignment: AlignmentDirectional.topCenter,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Tokens.ink,
              ),
            ),
          ),
        ),
        const SizedBox(height: Tokens.s6),
        SizedBox(
          height: isArabic ? 22.5 : 18.5,
          child: Align(
            alignment: AlignmentDirectional.topCenter,
            child: Text(
              trip,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, color: Tokens.muted),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    required this.ink,
  });

  final String value;
  final String label;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Tokens.s5,
        Tokens.s7,
        Tokens.s5,
        Tokens.s7,
      ),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r2xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: Tokens.s2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Tokens.muted),
          ),
        ],
      ),
    );
  }
}

class _LogRow {
  const _LogRow({required this.id, required this.band, required this.meta});

  final String id;
  final String band;
  final String meta;
}

class _TripLog extends StatelessWidget {
  const _TripLog({required this.rows});

  final List<_LogRow> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: Tokens.s9,
        vertical: Tokens.s3,
      ),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => context.push(
                '/place/${Uri.encodeComponent(rows[i].id)}',
              ),
              child: Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: Tokens.s7,
                ),
                decoration: BoxDecoration(
                  border: i == rows.length - 1
                      ? null
                      : const Border(
                          bottom: BorderSide(color: Tokens.lineSoft),
                        ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Tokens.bandColor(rows[i].band),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: Tokens.s6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rows[i].id,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Tokens.ink,
                            ),
                          ),
                          const SizedBox(height: Tokens.s1),
                          Text(
                            rows[i].meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Tokens.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Tokens.s3),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: Tokens.subtle,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GhostButton extends StatelessWidget {
  const _GhostButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        // `height:58px` with CSS content-box sizing plus its 1px border: 60 painted pixels,
        // which is also the height the borderless Done button stretches to next to it.
        height: 60,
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

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        // Stretched by the row to the ghost button's 60 px, as in the mockup.
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Tokens.primary,
          borderRadius: BorderRadius.circular(Tokens.r2xl),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Tokens.surface,
          ),
        ),
      ),
    );
  }
}

/// `m5 12 5 5L20 7` with `stroke-width:2.6` on a 24 unit grid — the mockup's arrival tick.
class _ArrivalTickPainter extends CustomPainter {
  const _ArrivalTickPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 24;
    canvas.drawPath(
      Path()
        ..moveTo(5 * unit, 12 * unit)
        ..lineTo(10 * unit, 17 * unit)
        ..lineTo(20 * unit, 7 * unit),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * unit
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArrivalTickPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// The badge's `box-shadow:0 14px 30px` glow, painted with a `MaskFilter` so the harness does
/// not flatten it into a silhouette.
class _ArrivalGlowPainter extends CustomPainter {
  const _ArrivalGlowPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2 + 14),
      size.width / 2,
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15),
    );
  }

  @override
  bool shouldRepaint(_ArrivalGlowPainter oldDelegate) =>
      oldDelegate.color != color;
}
