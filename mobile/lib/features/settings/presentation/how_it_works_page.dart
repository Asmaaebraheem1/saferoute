import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';

/// Port of `design/en/HowItWorks.html` — three numbered steps, the "can" and
/// "cannot" lists and the data-source footnote.
class HowItWorksPage extends StatelessWidget {
  const HowItWorksPage({super.key});

  static const _stepKeys = [
    ('how.step1.title', 'how.step1.body'),
    ('how.step2.title', 'how.step2.body'),
    ('how.step3.title', 'how.step3.body'),
  ];

  static const _canKeys = [
    'how.can.one',
    'how.can.two',
    'how.can.three',
  ];

  static const _cantKeys = ['how.cant.one', 'how.cant.two'];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      // No SafeArea: the app draws edge to edge, so the mockup's `54px 20px 28px`
      // padding is used literally (it already includes the status bar).
      body: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          Tokens.s10,
          DesignLayout.topGap(context),
          Tokens.s10,
          Tokens.s14,
        ),
        // The mockup leaves line-height at `normal` (1.21 for Inter, 1.5 for
        // IBM Plex Sans Arabic); the inherited 1.45 makes every line taller.
        child: DefaultTextStyle.merge(
          style: TextStyle(height: isArabic ? 1.5 : 1.21),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- header ---------------------------------------------
              SizedBox(
                height: 50,
                child: Row(
                  children: [
                    _BackChip(onTap: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/settings');
                      }
                    }),
                    const SizedBox(width: Tokens.s6),
                    Expanded(
                      child: Text(
                        l.t('how.title'),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Tokens.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Tokens.s7),

              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: constraints.maxHeight),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < _stepKeys.length; i++) ...[
                              if (i > 0) const SizedBox(height: Tokens.s7),
                              _StepCard(
                                number: '${i + 1}',
                                title: l.t(_stepKeys[i].$1),
                                body: l.t(_stepKeys[i].$2),
                              ),
                            ],
                            const SizedBox(height: Tokens.s7),
                            _ListCard(
                              title: l.t('how.can.title'),
                              tint: Tokens.safeTint,
                              titleInk: Tokens.safeInk,
                              bulletInk: Tokens.safeDeep,
                              iconInk: Tokens.safeInk,
                              icon: Icons.check_rounded,
                              items: [for (final key in _canKeys) l.t(key)],
                            ),
                            const SizedBox(height: Tokens.s7),
                            _ListCard(
                              title: l.t('how.cant.title'),
                              tint: Tokens.cautionTint,
                              titleInk: Tokens.cautionInk,
                              bulletInk: Tokens.cautionDeep,
                              iconInk: Tokens.cautionInk,
                              icon: Icons.close_rounded,
                              items: [for (final key in _cantKeys) l.t(key)],
                            ),
                            // The mockup pins the footnote to the bottom.
                            const Spacer(),
                            const SizedBox(height: Tokens.s7),
                            Text(
                              l.t('how.source'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: Tokens.subtle,
                              ),
                            ),
                          ],
                        ),
                      ),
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

// ---------------------------------------------------------------------------------
// Page-local widgets mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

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
          // The mockup sets 48px + a 1px border with CSS content-box sizing, so the chip is
          // 50px; Flutter draws the border inside the box, hence 50 here.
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

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.title,
    required this.body,
  });

  final String number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Tokens.s8,
        Tokens.rLg,
        Tokens.s8,
        Tokens.rLg,
      ),
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
        border: Border.all(color: Tokens.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Tokens.primary,
              borderRadius: BorderRadius.circular(Tokens.rLg),
            ),
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Tokens.surface,
                fontFamily: Tokens.fontLatin,
              ),
            ),
          ),
          const SizedBox(width: Tokens.s7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The mockup's title line box is `16px × 1.20996 = 19.36`; Flutter rounds it to
                // 19, which makes every card half a pixel short and pulls the two list cards
                // below it up by a pixel.
                SizedBox(
                  height: isArabic ? 24 : 19.5,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Tokens.ink,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: Tokens.muted,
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

class _ListCard extends StatelessWidget {
  const _ListCard({
    required this.title,
    required this.tint,
    required this.titleInk,
    required this.bulletInk,
    required this.iconInk,
    required this.icon,
    required this.items,
  });

  final String title;
  final Color tint;
  final Color titleInk;
  final Color bulletInk;
  final Color iconInk;
  final IconData icon;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Tokens.s8,
        Tokens.rLg,
        Tokens.s8,
        Tokens.rLg,
      ),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(Tokens.r4xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: titleInk,
            ),
          ),
          const SizedBox(height: Tokens.s4),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: EdgeInsetsDirectional.only(
                bottom: i == items.length - 1 ? 0 : Tokens.s4,
              ),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: iconInk),
                  const SizedBox(width: Tokens.s4),
                  Expanded(
                    child: Text(
                      items[i],
                      style: TextStyle(fontSize: 14, color: bulletInk),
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
