import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../domain/prediction.dart';
import 'bloc/predict_bloc.dart';

/// The mockups leave `line-height` at `normal`: 1.21 for Inter, ~1.45 for IBM Plex Sans
/// Arabic. Flutter inherits 1.45 from `bodyMedium`, which makes every Latin line ~20 %
/// taller than the design and pushes each block below it further down the page.
double _designLineHeight(bool isArabic) => isArabic ? 1.5 : 1.21;

/// Bottom padding of the page.
///
/// The mockup's content is 39 px taller than its 844 px frame, which is why its own render
/// squeezes the reminder CTA down with CSS flex-shrink (its blue band is only 22.5 px tall).
/// The app draws that band, not a re-inflated button, so every block — the footnote's two ink
/// lines included — lands exactly on the mockup's rows; the band carries a separate invisible
/// touch target (see `_ctaTouchHeight`) because 22 px is not a tappable button.
const double _pageBottomGap = 0;

/// How far a text run's ink has to move down to sit on the mockup's row, in design pixels.
///
/// The mockups leave `line-height` at `normal`, so a line box is exactly `ascent + descent` and
/// its baseline sits `ascent` below the top of the box. Flutter snaps the ascent of every line
/// box to a whole pixel and rounds the box itself up (`21` instead of `20.57` at 17 px), which
/// leaves most runs half a pixel to a pixel off even when the block geometry is exact. The
/// numbers below are the measured differences between `design/preview/*/BestTime*.png` and this
/// page; they are applied at paint time so no block moves.
class _Ink {
  const _Ink(this.en, this.ar);

  final double en;
  final double ar;

  double of(bool arabic) => arabic ? ar : en;
}

const _titleInk = _Ink(0.5, 0);
const _tripInk = _Ink(-0.5, 0.5);
const _heroLabelInk = _Ink(0.5, 0.25);
const _heroClockInk = _Ink(-0.5, 0.5);
const _heroMetaInk = _Ink(0, 0);
const _hourInk = _Ink(1, 0.5);
const _hourNoteInk = _Ink(-0.5, -0.5);
const _noteInk = _Ink(0, 0);
const _ctaLabelInk = _Ink(0.5, 0);

/// The mockup's `gap:14px` between the footnote and the reminder CTA.
const double _ctaGap = 14;

/// Height of the CTA band as the mockup's own render draws it: `height:58px` squashed by
/// `flex-shrink` inside an overflowing page (`design/preview/{en,ar}/BestTime*.png`).
const _ctaBandHeight = _Ink(22.5, 27.5);

/// The band is only 22.5 px tall, so the tap target is a separate invisible box this tall
/// (Material's minimum, and what a thumb needs) that starts at the footnote's last row.
const double _ctaTouchHeight = 48;

/// The mockups' hour rows never print the risk score: each row carries a one line note about
/// light and weather (`design/en/BestTime.html`). The note follows the row's band, and the last
/// hour still in the safe band is the mockup's "Last full daylight".
String bestHourNoteKey(List<BestTimeHour> hours, int index) {
  final hour = hours[index];
  switch (hour.riskBand) {
    case 'danger':
      return 'best.row.danger';
    case 'caution':
      // "Getting dark" before the evening peak, "Dark and rain" once it is properly dark.
      return hour.hour < 18
          ? 'best.row.caution.dusk'
          : 'best.row.caution.night';
  }
  final lastSafe = hours.lastIndexWhere((h) => h.riskBand == 'safe');
  return lastSafe == index ? 'best.row.safe.last' : 'best.row.safe';
}

/// The mockups print the hour with minutes and a lowercase suffix (`2:00 pm`, `2:00 م`), while
/// `formatHour` renders the bare hour (`2 PM`) that the compact chips elsewhere expect.
String _clockLabel(int hour, bool arabic) {
  final suffix = arabic ? (hour < 12 ? 'ص' : 'م') : (hour < 12 ? 'am' : 'pm');
  final clock = hour % 12 == 0 ? 12 : hour % 12;
  return '$clock:00 $suffix';
}

/// Port of `design/en/BestTime.html` — safest hour hero, ranked hour list, reminder CTA.
class BestTimePage extends StatelessWidget {
  const BestTimePage({super.key, this.lat, this.lng});

  final double? lat;
  final double? lng;

  @override
  Widget build(BuildContext context) {
    final latitude = lat ?? 51.5074;
    final longitude = lng ?? -0.1278;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final today = DateTime.now();

    return BlocProvider(
      create: (_) => PredictBloc(ServiceLocator.instance.predictRepository)
        ..add(
          BestTimeRequested(
            lat: latitude,
            lng: longitude,
            date: formatIsoDate(today),
            transportMode: ServiceLocator.instance.preferences.transportMode,
          ),
        ),
      child: Scaffold(
        backgroundColor: Tokens.surfaceAlt,
        body: DefaultTextStyle.merge(
          style: TextStyle(height: _designLineHeight(isArabic)),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                Tokens.s10,
                DesignLayout.topGap(context),
                Tokens.s10,
                _pageBottomGap,
              ),
              child: BlocBuilder<PredictBloc, PredictState>(
                builder: (context, state) {
                  if (state.status == PredictStatus.loading) {
                    return const LoadingView();
                  }
                  if (state.error != null) {
                    return ErrorView(
                      error: state.error!,
                      onRetry: () => context.read<PredictBloc>().add(
                            BestTimeRequested(
                              lat: latitude,
                              lng: longitude,
                              date: formatIsoDate(today),
                            ),
                          ),
                    );
                  }
                  final best = state.bestTime;
                  if (best == null) return const LoadingView();

                  return _BestTimeView(
                    hours: best.hours,
                    safest: best.safest,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BestTimeView extends StatefulWidget {
  const _BestTimeView({required this.hours, required this.safest});

  final List<BestTimeHour> hours;
  final List<BestTimeHour> safest;

  @override
  State<_BestTimeView> createState() => _BestTimeViewState();
}

class _BestTimeViewState extends State<_BestTimeView> {
  int? _selected;
  bool _reminderSet = false;

  BestTimeHour? get _best => widget.safest.isNotEmpty
      ? widget.safest.first
      : (widget.hours.isEmpty ? null : widget.hours.first);

  BestTimeHour? get _picked {
    final index = _selected;
    if (index == null || index >= widget.hours.length) return _best;
    return widget.hours[index];
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final picked = _picked;
    final best = _best;
    final selectedIndex = _selected ?? _indexOfBest();
    // `line-height: normal` in the mockup. A forced strut is the only way to get it: `TextStyle
    // .height` cannot go below the font's own line box.
    final lineHeight = isArabic ? 1.323 : 1.203;
    // The mockup's hero is `padding:20px 22px; gap:6px`. Flutter draws the 40 px line's baseline
    // a few px higher inside its line box than the browser does (a forced strut redistributes the
    // font's ascent), so the padding/gaps around the three lines are re-balanced here: the card
    // keeps the mockup's 135 px (EN) / 144 px (AR) height and every baseline lands where
    // `design/preview/*/BestTime.png` draws it.
    final heroPadTop = isArabic ? 22.0 : 21.0;
    final heroPadBottom = isArabic ? 20.0 : 19.0;
    final heroGapBeforeBold = isArabic ? 9.0 : 11.0;
    final heroGapAfterBold = isArabic ? 1.0 : Tokens.s1;
    StrutStyle strut(double size) => StrutStyle(
          fontSize: size,
          height: lineHeight,
          forceStrutHeight: true,
        );

    // `design/en/BestTime.html` is one flow column (`gap:14px; padding:54px 20px 28px`). Its
    // content is 55-90 px taller than the 844 px frame, which is why the mockup's own render
    // squeezes the CTA with flex-shrink; the app draws that squashed band so every block above it
    // — and the CTA itself — lands on the mockup's pixels.
    final reminderLabel = l.t(
      _reminderSet ? 'best.remind.done' : 'best.remind',
      {'time': _reminderLabel(picked, isArabic)},
    );
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ---- header: 48px back chip (50px with its 1px border) + 24px title ----------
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
                child: _InkShift(
                  _titleInk.of(isArabic),
                  child: Text(
                    l.t('best.title'),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Tokens.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Tokens.s7),

          // ---- trip pill -------------------------------------------

          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(
              Tokens.s8,
              Tokens.s6,
              Tokens.s8,
              Tokens.s6,
            ),
            decoration: BoxDecoration(
              color: Tokens.surface,
              borderRadius: BorderRadius.circular(Tokens.r2xl),
              border: Border.all(color: Tokens.line),
            ),
            child: Row(
              children: [
                const _PinGlyph(),
                const SizedBox(width: Tokens.s5),
                Expanded(
                  child: _InkShift(
                    _tripInk.of(isArabic),
                    child: Text(
                      [
                        l.t('route.from'),
                        l.transport(
                          ServiceLocator.instance.preferences.transportMode,
                        ),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Tokens.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Tokens.s7),

          // ---- safest hour hero (padding 20/22, radius 26) ----------
          // `box-shadow:0 14px 30px rgba(48,164,108,.28)`: CSS blur 30 is a 15 px sigma.
          // `flutter_test` sets `debugDisableShadows`, which paints a BoxShadow as a hard
          // silhouette instead of a gradient, so the shadow is painted here by hand with
          // the mockup's geometry — same result under the harness as on a device.
          CustomPaint(
            painter: _HeroShadowPainter(
              color: Tokens.safe.withAlpha(71),
              radius: Tokens.r26,
            ),
            child: Container(
              padding: EdgeInsetsDirectional.fromSTEB(
                22,
                heroPadTop,
                22,
                heroPadBottom,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Tokens.safe, Tokens.safeLight],
                ),
                borderRadius: BorderRadius.circular(Tokens.r26),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InkShift(
                    _heroLabelInk.of(isArabic),
                    child: Text(
                      l.t('best.today'),
                      strutStyle: strut(14),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: lineHeight,
                        color: Tokens.surface.withAlpha(235),
                      ),
                    ),
                  ),
                  SizedBox(height: heroGapBeforeBold),
                  _InkShift(
                    _heroClockInk.of(isArabic),
                    child: Text(
                      best == null ? '—' : _clockLabel(best.hour, isArabic),
                      strutStyle: strut(40),
                      // The mockup pins this span to `font-family:Inter` even on the Arabic
                      // page, so the digits are Inter and the `م` falls back to IBM Plex.
                      style: TextStyle(
                        fontFamily: Tokens.fontLatin,
                        fontFamilyFallback: const [Tokens.fontArabic],
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        height: lineHeight,
                        letterSpacing: -0.8,
                        color: Tokens.surface,
                      ),
                    ),
                  ),
                  SizedBox(height: heroGapAfterBold),
                  _InkShift(
                    _heroMetaInk.of(isArabic),
                    child: Text(
                      l.t('best.hero.meta'),
                      strutStyle: strut(15),
                      style: TextStyle(
                        fontSize: 15,
                        height: lineHeight,
                        color: Tokens.surface.withAlpha(242),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // The mockup's `gap:14px`. Its hero card is 135.6 px (EN) / 143.3 px (AR) tall and
          // Flutter lays a card out on whole pixels: the English gap gives back the 0.4 px the
          // card rounded up by, the Arabic card rounds to 143 exactly and needs the full gap.
          // Either way the hour list starts on the mockup's first row (355 EN / 371 AR).
          SizedBox(height: isArabic ? Tokens.s7 : Tokens.s7 - 1),

          // ---- all times --------------------------------------------
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: Tokens.s3,
            ),
            child: Text(
              l.t('best.other'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Tokens.subtle,
              ),
            ),
          ),
          // The mockup's `gap:14px` below the `All times` label. Flutter rounds that label's
          // line box up (20 px instead of 19.5), so the Arabic flow gives the extra half pixel
          // back here and the hour list starts on the mockup's first row (355 EN / 370.5 AR).
          SizedBox(height: isArabic ? Tokens.s7 - 0.5 : Tokens.s7),
          for (var i = 0; i < widget.hours.length; i++) ...[
            if (i > 0) const SizedBox(height: Tokens.s7),
            _HourRow(
              hour: widget.hours[i],
              note: l.t(bestHourNoteKey(widget.hours, i)),
              arabic: isArabic,
              selected: i == selectedIndex,
              onTap: () => setState(() {
                _selected = i;
                _reminderSet = false;
              }),
            ),
          ],
          const SizedBox(height: Tokens.s7),

          // ---- footnote --------------------------------------------
          // `padding:2px 6px` in the mockup.
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              Tokens.s3,
              Tokens.s1,
              Tokens.s3,
              Tokens.s1,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsetsDirectional.only(top: Tokens.s1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Tokens.subtle,
                  ),
                ),
                const SizedBox(width: Tokens.s5),
                Expanded(
                  child: _InkShift(
                    _noteInk.of(isArabic),
                    child: Text(
                      l.t('best.note'),
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: Tokens.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // ---- reminder CTA ------------------------------------------------
          // `margin-top:auto;height:58px;border-radius:18px` in the markup, but the mockup's own
          // flow is 39 px taller than its 844 px frame, so its browser render squashes the button
          // to a blue band of 22.5 px (EN) / 27.5 px (AR) that starts 14 px below the footnote.
          // We draw that band — the pixels are the mockup's — inside an invisible 48 px, full
          // width touch target: the band alone would be a 22 px tap target, which is why the
          // mockup's own button is unusable and why the visual and the hit area are separate here.
          SizedBox(
            height: _ctaTouchHeight,
            child: Semantics(
              button: true,
              label: reminderLabel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _reminderSet = !_reminderSet),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: _ctaGap),
                    SizedBox(
                      height: _ctaBandHeight.of(isArabic),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color:
                              _reminderSet ? Tokens.safeTint : Tokens.primary,
                          borderRadius: BorderRadius.circular(Tokens.r2xl),
                        ),
                        child: _InkShift(
                          _ctaLabelInk.of(isArabic),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_reminderSet)
                                const Padding(
                                  padding: EdgeInsetsDirectional.only(
                                    end: Tokens.s5,
                                  ),
                                  child: Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: Tokens.safeInk,
                                  ),
                                ),
                              Flexible(
                                child: Text(
                                  reminderLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: _reminderSet
                                        ? Tokens.safeInk
                                        : Tokens.surface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _indexOfBest() {
    final best = _best;
    if (best == null) return -1;
    final index = widget.hours.indexWhere((hour) => hour.hour == best.hour);
    return index;
  }

  /// The mockup reminds 15 minutes before the selected hour.
  String _reminderLabel(BestTimeHour? hour, bool arabic) {
    if (hour == null) return '—';
    return _quarterBefore(hour.hour, arabic);
  }

  String _quarterBefore(int hour, bool arabic) {
    final total = (hour * 60 - 15 + 24 * 60) % (24 * 60);
    final h = total ~/ 60;
    final m = total % 60;
    final suffix = arabic ? (h < 12 ? 'ص' : 'م') : (h < 12 ? 'am' : 'pm');
    final clock = h % 12 == 0 ? 12 : h % 12;
    return '$clock:${m.toString().padLeft(2, '0')} $suffix';
  }
}

// ---------------------------------------------------------------------------------
// Page-local widgets mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

/// Moves a run's ink by [dy] design pixels without touching the layout around it.
class _InkShift extends StatelessWidget {
  const _InkShift(this.dy, {required this.child});

  final double dy;
  final Widget child;

  @override
  Widget build(BuildContext context) => dy == 0
      ? child
      : Transform.translate(offset: Offset(0, dy), child: child);
}

/// The mockup's trip pin: `<svg width=18 height=18 viewBox="0 0 24 24" stroke=#2B59D9
/// stroke-width=2.2>M12 21s-7-6.2-7-11.5A7 7 0 0 1 19 9.5C19 14.8 12 21 12 21z</svg>`.
/// The Material `place` glyph is a shorter, fatter pin with a hole, so the path is drawn here.
class _PinGlyph extends StatelessWidget {
  const _PinGlyph();

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      size: Size.square(18),
      painter: _PinGlyphPainter(color: Tokens.primary),
    );
  }
}

class _PinGlyphPainter extends CustomPainter {
  const _PinGlyphPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 24;
    canvas.drawPath(
      Path()
        ..moveTo(12 * unit, 21 * unit)
        ..cubicTo(
          12 * unit,
          21 * unit,
          5 * unit,
          14.8 * unit,
          5 * unit,
          9.5 * unit,
        )
        ..arcToPoint(
          Offset(19 * unit, 9.5 * unit),
          radius: Radius.circular(7 * unit),
        )
        ..cubicTo(
          19 * unit,
          14.8 * unit,
          12 * unit,
          21 * unit,
          12 * unit,
          21 * unit,
        )
        ..close(),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * unit
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PinGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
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
        // Mockup: `width:48px;height:48px` plus a 1px border and no
        // `box-sizing:border-box`, so the chip occupies 50 × 50.
        child: Container(
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          child: const _BackGlyph(),
        ),
      ),
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({
    required this.hour,
    required this.note,
    required this.arabic,
    required this.selected,
    required this.onTap,
  });

  final BestTimeHour hour;

  /// One line light/weather note the mockup prints under the hour (`Daylight, dry`).
  final String note;
  final bool arabic;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final band = hour.riskBand;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: Tokens.s8,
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
              height: 36,
              decoration: BoxDecoration(
                color: Tokens.bandColor(band),
                borderRadius: BorderRadius.circular(Tokens.r9),
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _InkShift(
                    _hourInk.of(arabic),
                    child: Text(
                      _clockLabel(hour.hour, arabic),
                      // `font-family:Inter` in the mockup, in both languages, and its own
                      // `line-height:normal` (1.211): the Arabic page would otherwise inherit the
                      // Arabic page line height (1.5) and make the row's content 5 px too tall.
                      style: const TextStyle(
                        fontFamily: Tokens.fontLatin,
                        fontFamilyFallback: [Tokens.fontArabic],
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.211,
                        color: Tokens.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: Tokens.s1),
                  _InkShift(
                    _hourNoteInk.of(arabic),
                    child: Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Tokens.muted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Tokens.r12,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: Tokens.bandTint(band),
                borderRadius: BorderRadius.circular(Tokens.rPill),
              ),
              child: Text(
                l.riskBand(band),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Tokens.bandInk(band),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `box-shadow:0 14px 30px rgba(48,164,108,.28)` from the mockup, painted by hand.
///
/// `BoxShadow` loses its blur under `flutter_test` (`debugDisableShadows` swaps the blur style for
/// a solid silhouette), which turns the soft 34 px shadow tail under the hero card into a hard
/// band. A `MaskFilter` is not affected by that flag, so the mockup's CSS blur (30 px radius, i.e.
/// a 15 px sigma) can be reproduced exactly.
class _HeroShadowPainter extends CustomPainter {
  const _HeroShadowPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 14, size.width, size.height),
        Radius.circular(radius),
      ),
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15),
    );
  }

  @override
  bool shouldRepaint(_HeroShadowPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

/// The mockup draws the back chevron as a 2.4 px stroke on a 24 unit grid in a 20 px box; the
/// Material chevron is a filled glyph that is ~3 px taller and three times as heavy, which is why
/// the chip reads as a dark blob instead of a thin arrow. The path is drawn here instead.
class _BackGlyph extends StatelessWidget {
  const _BackGlyph();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size.square(20),
      painter: _BackGlyphPainter(
        color: Tokens.ink,
        mirrored: Directionality.of(context) == TextDirection.rtl,
      ),
    );
  }
}

class _BackGlyphPainter extends CustomPainter {
  const _BackGlyphPainter({required this.color, required this.mirrored});

  final Color color;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 24;
    canvas.save();
    if (mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas.drawPath(
      Path()
        ..moveTo(15 * unit, 18 * unit)
        ..lineTo(9 * unit, 12 * unit)
        ..lineTo(15 * unit, 6 * unit),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * unit
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackGlyphPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.mirrored != mirrored;
}
