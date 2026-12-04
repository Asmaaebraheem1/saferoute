import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/utils/formatters.dart';
import '../../trips/domain/trip.dart';

/// Line height the mockups render single-line labels at.
///
/// The HTML never sets `line-height`, so a label is exactly the font's own ascent + descent
/// tall: `1.21 x font-size` for Inter and `1.5 x` for IBM Plex Sans Arabic. Flutter uses the
/// fonts' OS/2 win metrics instead (1.43 / 1.73), which would push every block below a label a
/// few pixels down the page; pinning this ratio lands them on the mockup's baselines.
double _lineHeight(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar' ? 1.5 : 1.21;

/// Port of `design/en/ShareTrip.html` — trip card, followers, auto-stop toggle, message
/// preview.
class ShareTripPage extends StatefulWidget {
  const ShareTripPage({super.key, this.tripId, this.route});

  final int? tripId;
  final RouteOption? route;

  @override
  State<ShareTripPage> createState() => _ShareTripPageState();
}

class _ShareTripPageState extends State<ShareTripPage> {
  bool _autoStop = true;
  bool _sent = false;

  /// Which followers get the link. The mockup shows the first two ticked.
  late final List<bool> _followers = [true, true, false];

  String _message(AppLocalizations l) {
    final route = widget.route;
    final distance = route == null ? null : formatDistance(route.distanceKm);
    return [
      l.t('app.name'),
      if (route != null)
        '${l.t('result.safest')}: $distance · '
            '${formatDuration(route.durationMin.toDouble())} · '
            '${l.t('risk.score')} ${route.riskScore.toStringAsFixed(0)}',
      if (widget.tripId != null)
        l.t('share.trip.id', {'id': '${widget.tripId}'}),
    ].join('\n');
  }

  Future<void> _send(AppLocalizations l) async {
    if (_sent) {
      setState(() => _sent = false);
      return;
    }
    setState(() => _sent = true);
    await Share.share(_message(l), subject: l.t('share.trip.title'));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final route = widget.route;
    final band = route?.riskBand ?? 'safe';
    final arrival = DateTime.now().add(
      Duration(minutes: route?.durationMin ?? 0),
    );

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
                    l.t('share.trip.title'),
                    style: TextStyle(
                      fontSize: 24,
                      height: _lineHeight(context),
                      fontWeight: FontWeight.w700,
                      color: Tokens.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Tokens.s7),

            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ---- trip card ---------------------------------
                    _TripCard(
                      from: l.t('route.from'),
                      to: widget.tripId == null
                          ? l.t('check.destination')
                          : l.t('share.trip.id', {'id': '${widget.tripId}'}),
                      arrival: l.t('drive.arrive', {
                        'time': formatHour(arrival.hour, arabic: isArabic),
                      }),
                      level: l.t('share.level.$band'),
                      band: band,
                    ),
                    const SizedBox(height: Tokens.s7),

                    // ---- follower caption --------------------------
                    Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: Tokens.s3,
                      ),
                      // The mockup's caption line box is `13px × 1.20996 = 15.73`; Flutter
                      // rounds it up to 16, which drops the list below it by half a pixel.
                      child: SizedBox(
                        height: isArabic ? 19.5 : 15.5,
                        child: Align(
                          alignment: AlignmentDirectional.topStart,
                          child: Text(
                            l.t('share.follow.title'),
                            style: TextStyle(
                              fontSize: 13,
                              height: _lineHeight(context),
                              fontWeight: FontWeight.w600,
                              color: Tokens.subtle,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: Tokens.s7),

                    // ---- followers ---------------------------------
                    _FollowerList(
                      contacts: [
                        (
                          initial: 'M',
                          name: l.t('sos.contact.mum'),
                          tint: Tokens.dangerTint,
                          ink: Tokens.dangerInk,
                        ),
                        (
                          initial: 'A',
                          name: l.t('sos.contact.ahmed'),
                          tint: Tokens.primaryTint3,
                          ink: Tokens.primary,
                        ),
                        (
                          initial: 'N',
                          name: l.t('share.contact.nour'),
                          tint: Tokens.safeTint,
                          ink: Tokens.safeInk,
                        ),
                      ],
                      selected: _followers,
                      onToggle: (index) => setState(
                        () => _followers[index] = !_followers[index],
                      ),
                    ),
                    const SizedBox(height: Tokens.s7),

                    // ---- auto stop ---------------------------------
                    GestureDetector(
                      onTap: () => setState(() => _autoStop = !_autoStop),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 64),
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          Tokens.s9,
                          0,
                          Tokens.s9,
                          0,
                        ),
                        decoration: BoxDecoration(
                          color: Tokens.surface,
                          borderRadius: BorderRadius.circular(Tokens.r3xl),
                          border: Border.all(color: Tokens.line),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    l.t('share.auto'),
                                    style: TextStyle(
                                      fontSize: 16,
                                      height: _lineHeight(context),
                                      fontWeight: FontWeight.w600,
                                      color: Tokens.ink,
                                    ),
                                  ),
                                  const SizedBox(height: Tokens.s1),
                                  Text(
                                    l.t('share.auto.note'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: _lineHeight(context),
                                      color: Tokens.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: Tokens.s6),
                            _SwitchTrack(on: _autoStop),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: Tokens.s7),

                    // ---- message preview ---------------------------
                    Container(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        Tokens.s8,
                        Tokens.s7,
                        Tokens.s8,
                        Tokens.s7,
                      ),
                      decoration: const BoxDecoration(
                        color: Tokens.primaryTint2,
                        borderRadius: BorderRadiusDirectional.only(
                          topStart: Radius.circular(Tokens.rXs),
                          topEnd: Radius.circular(Tokens.r3xl),
                          bottomStart: Radius.circular(Tokens.r3xl),
                          bottomEnd: Radius.circular(Tokens.r3xl),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.t('share.preview.label'),
                            style: TextStyle(
                              fontSize: 12,
                              height: _lineHeight(context),
                              fontWeight: FontWeight.w600,
                              color: Tokens.slateBlue,
                            ),
                          ),
                          const SizedBox(height: Tokens.s2),
                          Text(
                            _message(l),
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              color: Tokens.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Tokens.s7),

            // ---- send --------------------------------------------------
            GestureDetector(
              onTap: () => _send(l),
              child: Container(
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _sent ? Tokens.safeTint : Tokens.primary,
                  borderRadius: BorderRadius.circular(Tokens.r2xl),
                ),
                child: Text(
                  l.t(_sent ? 'share.sent' : 'share.send'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    height: _lineHeight(context),
                    fontWeight: FontWeight.w700,
                    color: _sent ? Tokens.safeInk : Tokens.surface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ink for the trip-level pill; the mockup shows the safe variant.
Color _levelInk(String band) => switch (band) {
      'danger' => Tokens.dangerInk,
      'caution' => Tokens.cautionInk,
      _ => Tokens.safeInk,
    };

// ---------------------------------------------------------------------------------
// Page-local widgets mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.from,
    required this.to,
    required this.arrival,
    required this.level,
    required this.band,
  });

  final String from;
  final String to;
  final String arrival;
  final String level;
  final String band;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Tokens.s9,
        Tokens.s8,
        Tokens.s9,
        Tokens.s8,
      ),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    const SizedBox(height: Tokens.s2),
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: Tokens.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(
                          vertical: Tokens.s2,
                        ),
                        color: Tokens.lineStrong,
                      ),
                    ),
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Tokens.ink,
                        borderRadius: BorderRadius.circular(Tokens.r3),
                      ),
                    ),
                    const SizedBox(height: Tokens.s2),
                  ],
                ),
                const SizedBox(width: Tokens.s6),
                Expanded(
                  // The mockup is two plain lines 14 px apart (`gap:14px`); the connector is
                  // drawn by the dots column next to them, so there is no rule between the two.
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        from,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          height: _lineHeight(context),
                          fontWeight: FontWeight.w600,
                          color: Tokens.ink,
                        ),
                      ),
                      const SizedBox(height: Tokens.s7),
                      Text(
                        to,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          height: _lineHeight(context),
                          fontWeight: FontWeight.w600,
                          color: Tokens.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Tokens.s6),
          Wrap(
            spacing: Tokens.s4,
            runSpacing: Tokens.s4,
            children: [
              _Pill(
                label: arrival,
                background: Tokens.fillQuiet,
                ink: Tokens.ink,
                weight: FontWeight.w600,
              ),
              _Pill(
                label: level,
                background: Tokens.bandTint(band),
                ink: _levelInk(band),
                weight: FontWeight.w700,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

typedef _Contact = ({String initial, String name, Color tint, Color ink});

/// The mockup's "Who can follow you?" card: one row per contact, each with a
/// 28px tick that is filled when the contact is selected.
class _FollowerList extends StatelessWidget {
  const _FollowerList({
    required this.contacts,
    required this.selected,
    required this.onToggle,
  });

  final List<_Contact> contacts;
  final List<bool> selected;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(Tokens.r3xl),
      child: Container(
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r3xl),
          border: Border.all(color: Tokens.line),
        ),
        child: Column(
          children: [
            // The mockup puts the 1 px separator *inside* each row's 60 px
            // (`min-height:60px;border-bottom:1px solid #F0F2F5`), so consecutive rows are
            // exactly 60 px apart; drawing it between the rows instead made every row after the
            // first one sit a pixel lower.
            for (var i = 0; i < contacts.length; i++)
              _FollowerRow(
                contact: contacts[i],
                on: selected[i],
                onTap: () => onToggle(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _FollowerRow extends StatelessWidget {
  const _FollowerRow({
    required this.contact,
    required this.on,
    required this.onTap,
  });

  final _Contact contact;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: Tokens.s8,
        ),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Tokens.lineSoft)),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: contact.tint,
                shape: BoxShape.circle,
              ),
              child: Text(
                contact.initial,
                style: TextStyle(
                  fontSize: 16,
                  height: _lineHeight(context),
                  fontWeight: FontWeight.w700,
                  color: contact.ink,
                ),
              ),
            ),
            const SizedBox(width: Tokens.s6),
            Expanded(
              child: Text(
                contact.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  height: _lineHeight(context),
                  fontWeight: FontWeight.w600,
                  color: Tokens.ink,
                ),
              ),
            ),
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? Tokens.primary : Tokens.surface,
                shape: BoxShape.circle,
                border:
                    on ? null : Border.all(color: Tokens.lineStrong, width: 2),
              ),
              child: on
                  ? const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: Tokens.surface,
                    )
                  : null,
            ),
          ],
        ),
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
          // chip is 50px. Flutter draws borders inside the box, hence 50 here.
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          // The mockup mirrors the chevron in Arabic.
          child: const _BackGlyph(),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.background,
    required this.ink,
    required this.weight,
  });

  final String label;
  final Color background;
  final Color ink;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Tokens.r12,
        vertical: Tokens.s3,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(Tokens.rPill),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          height: _lineHeight(context),
          fontWeight: weight,
          color: ink,
        ),
      ),
    );
  }
}

class _SwitchTrack extends StatelessWidget {
  const _SwitchTrack({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 32,
      padding: const EdgeInsets.all(Tokens.r3),
      decoration: BoxDecoration(
        color: on ? Tokens.primary : Tokens.lineStrong,
        borderRadius: BorderRadius.circular(Tokens.r99),
      ),
      child: Align(
        alignment: on
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Tokens.surface,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Tokens.ink.withAlpha(51),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
