import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../settings/presentation/bloc/settings_cubit.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _index = 0;

  // The mockup's `vis` table: circle colour + ring tint + the inline stroke SVG
  // path (`viewBox 0 0 24 24`, stroke 1.8, round caps/joins, drawn at 78 px).
  // The ring tints `#DCE6FD` / `#D3F0E1` have no token, so they are page-local.
  static const _slides = [
    _Slide(
      title: 'onboarding.slide1.title',
      body: 'onboarding.slide1.body',
      color: Tokens.primary,
      ring: Color(0xFFDCE6FD),
      icon: _SlideIcon.pinCheck,
    ),
    _Slide(
      title: 'onboarding.slide2.title',
      body: 'onboarding.slide2.body',
      color: Tokens.caution,
      ring: Color(0xFFFFE7B8), // = Tokens.cautionTint4
      icon: _SlideIcon.map,
    ),
    _Slide(
      title: 'onboarding.slide3.title',
      body: 'onboarding.slide3.body',
      color: Tokens.safe,
      ring: Color(0xFFD3F0E1),
      icon: _SlideIcon.bell,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await context.read<SettingsCubit>().completeOnboarding();
    if (!mounted) return;
    final loggedIn = ServiceLocator.instance.preferences.isLoggedIn;
    context.go(loggedIn ? '/home' : '/login');
  }

  void _next() {
    if (_index == _slides.length - 1) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final last = _index == _slides.length - 1;
    // The mockup leaves the skip link at `line-height: normal` (1.21 for Inter,
    // 1.5 for IBM Plex Sans Arabic); the inherited 1.45 line box is ~4 px taller
    // and pushes the centred slide content down by half of that.
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Tokens.primaryTint2, Tokens.surfaceAlt],
            stops: [0, 0.6],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 54, 24, 36),
          child: Column(
            children: [
              // ---- skip -------------------------------------------------
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GestureDetector(
                    onTap: _finish,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 10,
                      ),
                      child: Text(
                        l.t('common.skip'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: isArabic ? 1.5 : 1.21,
                          color: Tokens.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // ---- slides -----------------------------------------------
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (value) => setState(() => _index = value),
                  itemBuilder: (context, index) =>
                      _SlideBody(slide: _slides[index], l: l),
                ),
              ),
              // ---- dots -------------------------------------------------
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _slides.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: i == _index ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? Tokens.primary
                            : Tokens.primaryLighter,
                        borderRadius: BorderRadius.circular(Tokens.r99),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 26),
              // ---- cta --------------------------------------------------
              SizedBox(
                height: 58,
                width: double.infinity,
                child: FilledButton(
                  onPressed: _next,
                  style: FilledButton.styleFrom(
                    backgroundColor: Tokens.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Tokens.r2xl),
                    ),
                  ),
                  child: Text(
                    l.t(last ? 'onboarding.start' : 'common.next'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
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

class _SlideBody extends StatelessWidget {
  const _SlideBody({required this.slide, required this.l});

  final _Slide slide;
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 244,
          height: 244,
          decoration: BoxDecoration(color: slide.ring, shape: BoxShape.circle),
          child: Center(
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                color: slide.color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Tokens.ink.withValues(alpha: 0.18),
                    blurRadius: 40,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: Center(
                child: CustomPaint(
                  size: const Size.square(78),
                  painter: _SlideGlyphPainter(slide.icon),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 30),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Text(
            l.t(slide.title),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.25,
              color: Tokens.ink,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 314),
          child: Text(
            l.t(slide.body),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              height: 1.65,
              color: Tokens.muted,
            ),
          ),
        ),
      ],
    );
  }
}

class _Slide {
  const _Slide({
    required this.title,
    required this.body,
    required this.color,
    required this.ring,
    required this.icon,
  });

  final String title;
  final String body;
  final Color color;
  final Color ring;
  final _SlideIcon icon;
}

enum _SlideIcon { pinCheck, map, bell }

/// Draws the mockup's inline SVG (`viewBox 0 0 24 24`, `stroke-width 1.8`,
/// round caps and joins) scaled to the slot size, so the glyph's ink matches the
/// design instead of the closest Material icon.
class _SlideGlyphPainter extends CustomPainter {
  const _SlideGlyphPainter(this.glyph);

  final _SlideIcon glyph;

  Path _path(double scale) {
    final p = Path();
    Offset o(double x, double y) => Offset(x * scale, y * scale);
    switch (glyph) {
      case _SlideIcon.pinCheck:
        // M12 21s-7-6.2-7-11.5A7 7 0 0 1 19 9.5C19 14.8 12 21 12 21z
        p.moveTo(12 * scale, 21 * scale);
        p.cubicTo(12 * scale, 21 * scale, 5 * scale, 14.8 * scale, 5 * scale,
            9.5 * scale);
        p.arcToPoint(o(19, 9.5),
            radius: Radius.circular(7 * scale), clockwise: true);
        p.cubicTo(19 * scale, 14.8 * scale, 12 * scale, 21 * scale, 12 * scale,
            21 * scale);
        p.close();
        // M9.3 9.6l2 2 3.5-3.7
        p.moveTo(9.3 * scale, 9.6 * scale);
        p.lineTo(11.3 * scale, 11.6 * scale);
        p.lineTo(14.8 * scale, 7.9 * scale);
      case _SlideIcon.map:
        // M9 4 3 6v14l6-2 6 2 6-2V4l-6 2zM9 4v14M15 6v14
        p.moveTo(9 * scale, 4 * scale);
        p.lineTo(3 * scale, 6 * scale);
        p.lineTo(3 * scale, 20 * scale);
        p.lineTo(9 * scale, 18 * scale);
        p.lineTo(15 * scale, 20 * scale);
        p.lineTo(21 * scale, 18 * scale);
        p.lineTo(21 * scale, 4 * scale);
        p.lineTo(15 * scale, 6 * scale);
        p.close();
        p.moveTo(9 * scale, 4 * scale);
        p.lineTo(9 * scale, 18 * scale);
        p.moveTo(15 * scale, 6 * scale);
        p.lineTo(15 * scale, 20 * scale);
      case _SlideIcon.bell:
        // M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21h4
        p.moveTo(6 * scale, 8 * scale);
        p.arcToPoint(o(18, 8),
            radius: Radius.circular(6 * scale), clockwise: true);
        p.cubicTo(6 * scale, 15 * scale, 9 * scale, 17 * scale, 9 * scale,
            17 * scale);
        p.lineTo(3 * scale, 17 * scale);
        p.cubicTo(
            3 * scale, 17 * scale, 6 * scale, 15 * scale, 6 * scale, 8 * scale);
        p.moveTo(10 * scale, 21 * scale);
        p.lineTo(14 * scale, 21 * scale);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    final paint = Paint()
      ..color = Tokens.surface
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(_path(scale), paint);
  }

  @override
  bool shouldRepaint(_SlideGlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph;
}
