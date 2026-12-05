import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' as intl;

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/design_frame.dart';
import '../../alerts/domain/alert.dart';

/// Alerts — port of `screens/en/Alerts.dc.html` at the same coordinates and sizes.
class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key});

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  List<AppAlert> _alerts = const [];
  bool _loading = true;
  bool _signedIn = false;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _signedIn = ServiceLocator.instance.preferences.isLoggedIn;
    _load();
  }

  Future<void> _load() async {
    if (!_signedIn) {
      setState(() => _loading = false);
      return;
    }
    try {
      final locale = Localizations.localeOf(context).languageCode;
      final alerts = await ServiceLocator.instance.alertsRepository.list(
        locale: locale,
      );
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _loading = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _markAll() async {
    await ServiceLocator.instance.alertsRepository.markAllRead();
    await _load();
  }

  Future<void> _open(AppAlert alert) async {
    if (!alert.isRead) {
      await ServiceLocator.instance.alertsRepository.markRead(alert.id);
      await _load();
    }
    final cellId = alert.cellId;
    if (cellId != null && cellId.isNotEmpty && mounted) {
      await context.push('/place/${Uri.encodeComponent(cellId)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final unread = _alerts.where((alert) => !alert.isRead).length;
    final today = <AppAlert>[];
    final earlier = <AppAlert>[];
    for (final alert in _alerts) {
      (_isToday(alert.createdAt) ? today : earlier).add(alert);
    }

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: DesignFrame(
        child: Padding(
          padding: DesignLayout.pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- back + title -------------------------------------------
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    _BackButton(onTap: _back),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l.t('alerts.title'),
                        style: TextStyle(
                          fontSize: 24,
                          height: _normalHeight(context),
                          fontWeight: FontWeight.w700,
                          color: Tokens.ink,
                        ),
                      ),
                    ),
                    if (unread > 0 && _signedIn)
                      GestureDetector(
                        onTap: _markAll,
                        child: Text(
                          l.t('alerts.mark.all'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Tokens.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ---- list ---------------------------------------------------
              Expanded(child: _body(l, today, earlier)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(
    AppLocalizations l,
    List<AppAlert> today,
    List<AppAlert> earlier,
  ) {
    if (!_signedIn) {
      return EmptyView(message: l.t('auth.login.subtitle'));
    }
    if (_loading) return const LoadingView();
    if (_alerts.isEmpty) {
      return EmptyView(
        message: l.t('alerts.empty'),
        icon: Icons.notifications_none,
      );
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        if (today.isNotEmpty) ...[
          _SectionLabel(text: l.t('alerts.today')),
          const SizedBox(height: 14),
          for (var i = 0; i < today.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            _AlertCard(alert: today[i], onTap: () => _open(today[i])),
          ],
        ],
        if (earlier.isNotEmpty) ...[
          // 14 parent gap + the mockup's 6px margin above the caption
          Padding(
            padding: const EdgeInsets.only(top: 20.5),
            child: _SectionLabel(text: l.t('alerts.earlier')),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < earlier.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            _AlertCard(alert: earlier[i], onTap: () => _open(earlier[i])),
          ],
        ],
      ],
    );
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }
}

// ---------------------------------------------------------------------------------
// Widgets below mirror the mockup markup one-to-one (size, radius, colour, shadow).
// ---------------------------------------------------------------------------------

bool _isToday(String createdAt) {
  final stamp = DateTime.tryParse(createdAt);
  if (stamp == null) return false;
  final local = stamp.toLocal();
  final now = DateTime.now();
  return local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
}

/// The mockups leave `line-height` at `normal`, i.e. the font's own line box. Measured
/// against `design/preview` that is ~1.21 for Inter and ~1.45 for IBM Plex Sans Arabic,
/// while the inherited default is 1.45 everywhere — which is why every block is a couple
/// of pixels too tall in English without this.
double _normalHeight(BuildContext context) => _isArabic(context) ? 1.55 : 1.211;

/// CSS keeps a block's line box fractional (`13px × 1.20996 = 15.73`); Flutter rounds every
/// line box up to a whole logical pixel, which pushes the first alert card down by half a pixel
/// and every following block with it. Blocks that carry the flow are therefore given the height
/// the mockup gives them (rounded to the 0.5 px grid the renders snap to) and the text inside is
/// aligned to its top.
double _labelBox(BuildContext context) => _isArabic(context) ? 19.5 : 15.5;
double _titleBox(BuildContext context) => _isArabic(context) ? 22.5 : 18.5;

/// Chrome places a line's baseline inside its line box half a pixel higher than Flutter does
/// for these two sizes; the mockups were rendered by Chrome, so the text is nudged by the
/// difference (0.5 px = one device pixel at the design's 2x).
class _DesignBaseline extends StatelessWidget {
  const _DesignBaseline({required this.dy, required this.child});

  final double dy;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Transform.translate(offset: Offset(0, dy), child: child);
}

/// `9:05` for today's alerts, `Yesterday`, the weekday for the last week and `21/6`
/// for anything older — the mockup's rule.
String _timeLabel(BuildContext context, AppLocalizations l, String createdAt) {
  final stamp = DateTime.tryParse(createdAt)?.toLocal();
  if (stamp == null) return '';
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(stamp.year, stamp.month, stamp.day))
      .inDays;
  if (days <= 0) {
    return '${stamp.hour}:${stamp.minute.toString().padLeft(2, '0')}';
  }
  if (days == 1) return l.t('alerts.yesterday');
  if (days < 7) {
    // Arabic has no shorter form: `EEE` is already the full weekday name.
    return intl.DateFormat('EEE', Localizations.localeOf(context).toString())
        .format(stamp);
  }
  return '${stamp.day}/${stamp.month}';
}

/// Icon, tint and ink for an alert kind — the mockup's literal pairs.
({Color tint, Color ink, IconData icon}) _alertStyle(String kind) =>
    switch (kind) {
      'weather' => (
          tint: Tokens.cautionTint,
          ink: Tokens.cautionInk,
          icon: Icons.cloud_outlined,
        ),
      'hotspot' => (
          tint: Tokens.dangerTint,
          ink: Tokens.dangerInk,
          icon: Icons.warning_amber_rounded,
        ),
      'trip' => (
          tint: Tokens.safeTint,
          ink: Tokens.safeInk,
          icon: Icons.check_rounded,
        ),
      // Sunset / darkness warning and a newly marked danger spot.
      'dark' => (
          tint: Tokens.primaryTint3,
          ink: Tokens.primary,
          icon: Icons.dark_mode_outlined,
        ),
      'spot' => (
          tint: Tokens.cautionTint,
          ink: Tokens.cautionInk,
          icon: Icons.place_outlined,
        ),
      _ => (
          tint: Tokens.primaryTint3,
          ink: Tokens.primary,
          icon: Icons.notifications_none_rounded,
        ),
    };

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).t('common.back'),
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          // Mockup: `48px` + a 1px border each side (content-box) => 50 x 50.
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          // The mockup mirrors the chevron in Arabic (`transform:scaleX(-1)`).
          child: const _BackGlyph(),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: SizedBox(
        height: _labelBox(context),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              height: _normalHeight(context),
              fontWeight: FontWeight.w600,
              color: Tokens.subtle,
            ),
          ),
        ),
      ),
    );
  }
}

bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.onTap});

  final AppAlert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final arabic = _isArabic(context);
    final style = _alertStyle(alert.kind);
    final time = _timeLabel(context, l, alert.createdAt);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r3xl),
          border: Border.all(color: Tokens.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: style.tint,
                borderRadius: BorderRadius.circular(Tokens.rLg),
              ),
              child: Icon(style.icon, size: 22, color: style.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: _titleBox(context) - 0.5,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _DesignBaseline(
                            dy: -0.5,
                            child: Text(
                              alert.title,
                              style: TextStyle(
                                fontSize: 15,
                                height: arabic ? 1.55 : 1.211,
                                fontWeight: FontWeight.w700,
                                color: Tokens.ink,
                              ),
                            ),
                          ),
                        ),
                        if (time.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            time,
                            style: TextStyle(
                              fontSize: 12,
                              height: _normalHeight(context),
                              color: Tokens.subtle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 3.5),
                  _DesignBaseline(
                    dy: 0.5,
                    child: Text(
                      alert.body,
                      strutStyle: const StrutStyle(
                        fontSize: 14,
                        height: 1.464,
                        forceStrutHeight: true,
                      ),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.464,
                        color: Tokens.muted,
                      ),
                    ),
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
