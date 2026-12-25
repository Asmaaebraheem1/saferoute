import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/widgets/risk_map.dart';
import '../../trips/domain/trip.dart';

/// The mockups leave `line-height` at `normal`, i.e. the font's own metrics: 1.21 for Inter
/// and 1.5 for IBM Plex Sans Arabic (its hhea ascent 1085 + descent 415 over 1000 upem).
/// Flutter inherits 1.45 from `bodyMedium`, which makes every line a few pixels too tall.
double _designLineHeight(bool isArabic) => isArabic ? 1.5 : 1.21;

/// The mockup pins the two map buttons to the frame, independently of how tall the danger
/// banner's copy renders: voice at 198, SOS at 262 (both 52 × 52, 16 from the inline end).
const double _voiceTop = 198;
const double _sosTop = 262;

/// How far the banner's 32 px shadow reaches below its edge (the mockup's falloff).
const double _bannerShadowHeight = 42;

/// The point [fraction] (0..1) of the way along a GeoJSON `[lng, lat]` line.
MapPoint? _pointAlong(List<List<double>> geometry, double fraction) {
  final points = [
    for (final p in geometry)
      if (p.length > 1) MapPoint(p[1], p[0]),
  ];
  if (points.isEmpty) return null;
  if (points.length == 1) return points.first;
  final t = fraction.clamp(0.0, 1.0);
  // Simple Euclidean lengths are plenty for a position dot on a map.
  final lengths = <double>[];
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    final dLat = points[i].lat - points[i - 1].lat;
    final dLng = points[i].lng - points[i - 1].lng;
    final squared = dLat * dLat + dLng * dLng;
    final d = squared <= 0 ? 0.0 : math.sqrt(squared);
    lengths.add(d);
    total += d;
  }
  if (total <= 0) return points.first;
  var remaining = total * t;
  for (var i = 1; i < points.length; i++) {
    final segment = lengths[i - 1];
    if (remaining <= segment || i == points.length - 1) {
      final ratio = segment <= 0 ? 0.0 : (remaining / segment).clamp(0.0, 1.0);
      return MapPoint(
        points[i - 1].lat + (points[i].lat - points[i - 1].lat) * ratio,
        points[i - 1].lng + (points[i].lng - points[i - 1].lng) * ratio,
      );
    }
    remaining -= segment;
  }
  return points.last;
}

/// `9:52 pm` / `9:52 م` — the mockup prints hour *and* minutes; `formatHour` only knows the
/// hour and upper-cases the suffix, which is a pixel and a wording difference.
String _clockLabel(DateTime time, {required bool arabic}) {
  final suffix =
      arabic ? (time.hour < 12 ? 'ص' : 'م') : (time.hour < 12 ? 'am' : 'pm');
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '$hour:${time.minute.toString().padLeft(2, '0')} $suffix';
}

/// Port of `design/en/Drive.html` — full-bleed map, danger banner, drive sheet.
class DrivePage extends StatefulWidget {
  const DrivePage({super.key, required this.plan, required this.selected});

  final TripPlan plan;
  final RouteOption selected;

  @override
  State<DrivePage> createState() => _DrivePageState();
}

class _DrivePageState extends State<DrivePage> {
  late final Stopwatch _stopwatch;
  Timer? _ticker;
  int? _tripId;
  bool _ending = false;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _stopwatch = Stopwatch()..start();
    _tripId = widget.plan.tripId;
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
    _start();
  }

  Future<void> _start() async {
    final trips = ServiceLocator.instance.tripsRepository;
    final id = _tripId;
    if (id != null) {
      try {
        await trips.updateStatus(id, 'active');
      } catch (_) {
        // offline: the local session continues, the queue retries later
      }
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  Future<void> _end() async {
    setState(() => _ending = true);
    final id = _tripId;
    if (id != null) {
      try {
        await ServiceLocator.instance.tripsRepository.updateStatus(
          id,
          'completed',
        );
      } catch (_) {}
    }
    if (!mounted) return;
    context.pushReplacement(
      '/summary',
      extra: {'tripId': id, 'plan': widget.plan, 'selected': widget.selected},
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final route = widget.selected;
    final elapsed = _stopwatch.elapsed;
    final remaining = (route.durationMin - elapsed.inMinutes).clamp(0, 999);
    final arrival = DateTime.now().add(Duration(minutes: remaining));

    return Scaffold(
      backgroundColor: Tokens.mapBg,
      body: DefaultTextStyle.merge(
        style: TextStyle(height: _designLineHeight(isArabic)),
        child: Stack(
          children: [
            // ---- map ----------------------------------------------------
            // Real street map fitted to the route, with the chosen geometry drawn and the
            // position dot advancing along it as the drive progresses.
            Positioned.fill(
              child: RiskMap(
                cells: const [],
                lines: [
                  if (route.geometry.isNotEmpty)
                    MapLine(points: route.geometry, width: 6),
                ],
                userPoint: route.durationMin > 0
                    ? _pointAlong(
                        route.geometry,
                        elapsed.inSeconds / (route.durationMin * 60),
                      )
                    : _pointAlong(route.geometry, 0),
                interactive: false,
                fitKey: route.label,
                padding: const EdgeInsets.all(64),
                maxZoom: 16,
                attributionBottom: 320,
              ),
            ),

            // ---- danger banner --------------------------------------------
            // edge to edge: no status-bar inset, the mockup's 54 is the first baseline
            PositionedDirectional(
              top: DesignLayout.topGap(context),
              start: Tokens.s8,
              end: Tokens.s8,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _DangerBanner(
                    label: l.t('drive.danger.ahead'),
                    value: l.t('drive.danger.distance'),
                    detail: l.t('drive.danger.notes'),
                  ),
                  // The mockup draws a soft 32 px shadow under the banner. A blurred box
                  // shadow is flattened to a hard rectangle whenever shadows are disabled
                  // (widget tests), so the falloff is drawn as a gradient instead — it looks
                  // the same on device and keeps the mockup's band of shading.
                  Positioned(
                    left: Tokens.s2,
                    right: Tokens.s2,
                    bottom: -_bannerShadowHeight,
                    height: _bannerShadowHeight,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Tokens.ink.withAlpha(31),
                              Tokens.ink.withAlpha(28),
                              Tokens.ink.withAlpha(24),
                              Tokens.ink.withAlpha(19),
                              Tokens.ink.withAlpha(15),
                              Tokens.ink.withAlpha(12),
                              Tokens.ink.withAlpha(8),
                              Tokens.ink.withAlpha(5),
                              Tokens.ink.withAlpha(3),
                              Tokens.ink.withAlpha(2),
                              Tokens.ink.withAlpha(0),
                            ],
                            stops: const [
                              0,
                              0.1,
                              0.2,
                              0.3,
                              0.4,
                              0.5,
                              0.6,
                              0.7,
                              0.8,
                              0.9,
                              1,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ---- voice + SOS buttons --------------------------------------
            PositionedDirectional(
              top: _voiceTop,
              end: Tokens.s8,
              child: _SquareButton(
                semantic: l.t('drive.voice'),
                onTap: () => setState(() => _muted = !_muted),
                background: Tokens.surface,
                shadow: Tokens.shadowFloat,
                child: Icon(
                  _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  size: 22,
                  color: _muted ? Tokens.subtle : Tokens.primary,
                ),
              ),
            ),
            PositionedDirectional(
              top: _sosTop,
              end: Tokens.s8,
              child: Semantics(
                button: true,
                label: 'SOS',
                child: GestureDetector(
                  onTap: () => context.push('/sos'),
                  child: Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Tokens.danger,
                      borderRadius: BorderRadius.circular(Tokens.r2xl),
                      boxShadow: [
                        BoxShadow(
                          color: Tokens.danger.withAlpha(89),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Text(
                      'SOS',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Tokens.surface,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // ---- drive sheet ----------------------------------------------
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The mockup's `0 -10px 30px rgba(16,32,64,.10)` sheet shadow: a 34 px
                  // falloff above the sheet, drawn as a gradient for the same reason as the
                  // banner's (blurred shadows are flattened in widget tests).
                  IgnorePointer(
                    child: SizedBox(
                      height: 34,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Tokens.ink.withAlpha(0),
                              Tokens.ink.withAlpha(1),
                              Tokens.ink.withAlpha(3),
                              Tokens.ink.withAlpha(6),
                              Tokens.ink.withAlpha(9),
                              Tokens.ink.withAlpha(11),
                              Tokens.ink.withAlpha(15),
                              Tokens.ink.withAlpha(18),
                            ],
                            stops: const [
                              0,
                              0.118,
                              0.265,
                              0.412,
                              0.559,
                              0.706,
                              0.853,
                              1,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _DriveSheet(
                    title: l.t('drive.slowdown.speed'),
                    zone: l.t('drive.zone.distance'),
                    eta: l.t('drive.minutes', {'count': '$remaining'}),
                    etaLabel: l.t('drive.arrive', {
                      'time': _clockLabel(arrival, arabic: isArabic),
                    }),
                    left: l.t('drive.left.count', {
                      'count': '${route.hotspots.length}',
                    }),
                    leftLabel: l.t('drive.left.label'),
                    endLabel: l.t('drive.end'),
                    busy: _ending,
                    onEnd: _ending ? null : _end,
                  ),
                ],
              ),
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

class _DangerBanner extends StatelessWidget {
  const _DangerBanner({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    // The mockup's banner is content sized: icon 16 in, text column of three lines with 2 px
    // between them (121 px tall in English, 120 in Arabic). Pinning a minimum keeps the map
    // buttons on their absolute marks when a locale renders the copy shorter.
    return Container(
      constraints: const BoxConstraints(minHeight: 116),
      alignment: AlignmentDirectional.center,
      padding: const EdgeInsets.all(Tokens.s8),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r24),
        border: Border.all(color: Tokens.dangerLine, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Tokens.danger,
              borderRadius: BorderRadius.circular(Tokens.r2xl),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              size: 30,
              color: Tokens.surface,
            ),
          ),
          const SizedBox(width: Tokens.s7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Tokens.dangerInk,
                  ),
                ),
                const SizedBox(height: Tokens.s1),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Tokens.ink,
                  ),
                ),
                const SizedBox(height: Tokens.s1),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: Tokens.body),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.semantic,
    required this.onTap,
    required this.child,
    required this.background,
    required this.shadow,
  });

  final String semantic;
  final VoidCallback onTap;
  final Widget child;
  final Color background;
  final List<BoxShadow> shadow;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantic,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(Tokens.r2xl),
            boxShadow: shadow,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _DriveSheet extends StatelessWidget {
  const _DriveSheet({
    required this.title,
    required this.zone,
    required this.eta,
    required this.etaLabel,
    required this.left,
    required this.leftLabel,
    required this.endLabel,
    required this.busy,
    required this.onEnd,
  });

  final String title;
  final String zone;
  final String eta;
  final String etaLabel;
  final String left;
  final String leftLabel;
  final String endLabel;
  final bool busy;
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Tokens.r30),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            Tokens.s10,
            Tokens.r4xl,
            Tokens.s10,
            Tokens.r30,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  // The mockup's roundel is a 30 mph limit sign, not the trip's risk score:
                  // a 7 px red ring around the digits.
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Tokens.danger, width: 7),
                    ),
                    child: const Text(
                      '30',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Tokens.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: Tokens.s7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Tokens.ink,
                          ),
                        ),
                        const SizedBox(height: Tokens.s1),
                        Text(
                          zone,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Tokens.s9),
              Row(
                children: [
                  Expanded(
                    child: _SheetStat(value: eta, label: etaLabel),
                  ),
                  const SizedBox(width: Tokens.s5),
                  Expanded(
                    child: _SheetStat(value: left, label: leftLabel),
                  ),
                ],
              ),
              const SizedBox(height: Tokens.s9),
              GestureDetector(
                onTap: onEnd,
                child: Container(
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Tokens.dangerTint,
                    borderRadius: BorderRadius.circular(Tokens.r2xl),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Tokens.dangerInk,
                          ),
                        )
                      : Text(
                          endLabel,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Tokens.dangerInk,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetStat extends StatelessWidget {
  const _SheetStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Tokens.s7,
        Tokens.s6,
        Tokens.s7,
        Tokens.s6,
      ),
      decoration: BoxDecoration(
        color: Tokens.fillQuiet,
        borderRadius: BorderRadius.circular(Tokens.rXl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The mockup stacks the value and its label with no gap between the two lines.
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Tokens.ink,
            ),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Tokens.muted),
          ),
        ],
      ),
    );
  }
}
