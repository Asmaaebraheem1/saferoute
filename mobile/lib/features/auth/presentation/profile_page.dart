import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import 'bloc/auth_bloc.dart';

/// My profile — port of `design/en/Profile.html`.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const _modes = ['car', 'motorcycle', 'bicycle', 'walking'];

  /// The API stores five-year bands, the mockup shows four wider groups, so each
  /// chip covers the stored bands in its range and saves the first of them.
  static const _ageChips = [
    ('profile.age.1', '16-24', ['16-24']),
    ('profile.age.2', '25-34', ['25-34', '35-44']),
    ('profile.age.3', '45-54', ['45-54', '55-64']),
    ('profile.age.4', '65+', ['65+']),
  ];

  /// The mockup labels this row `Car / Motorbike / Bicycle / On foot`, which is
  /// not what `auth.transport.*` says on the setup and check screens, so the
  /// profile has its own copy keys.
  static const _modeKeys = {
    'car': 'profile.mode.car',
    'motorcycle': 'profile.mode.motorcycle',
    'bicycle': 'profile.mode.bicycle',
    'walking': 'profile.mode.walking',
  };

  /// Flutter rasterises glyphs on whole device pixels (two per design pixel at
  /// 2×) while the mockup keeps Chrome's fractional baselines, so a text run can
  /// land half a design pixel high or low even when its line box is exact. These
  /// are paint-only corrections measured against `design/preview/profile-en.png`
  /// with a sub-pixel ink centroid; none of them move the layout.
  static const _captionShift = 0.0;
  static const _caption3Shift = -0.5;
  static const _avatarNameShift = 0.5;
  static const _inputTextShift = 0.0;
  static const _ageLabelShift = -1.0;
  static const _noteShift = -0.25;

  /// Chrome lays a 13 px caption out in a 15.74 px line box (13 × the font's own
  /// 1.2108) and keeps the fraction; Flutter rounds the line box up to 16 *and*
  /// snaps the glyph rows to whole device pixels, so each caption block measures
  /// 0.43 px taller than the mockup's. Every gap below a caption is shortened by
  /// that much, which keeps the four labels, both inputs and both chip rows on
  /// exactly the rows `design/preview/profile-*.png` draws them at.
  static const _captionSlack = 0.43;

  late final TextEditingController _name;
  late final String _email;
  late String _mode;
  late String _band;

  @override
  void initState() {
    super.initState();
    final prefs = ServiceLocator.instance.preferences;
    _name = TextEditingController(text: prefs.displayName ?? '');
    _email = prefs.email ?? '';
    _mode = prefs.transportMode;
    _band = prefs.ageBand;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final l = AppLocalizations.of(context);
    context.read<AuthBloc>().add(
          AuthProfileUpdated(
            displayName: _name.text.trim().isEmpty ? null : _name.text.trim(),
            transportMode: _mode,
            ageBand: _band,
          ),
        );
    ServiceLocator.instance.preferences.saveProfile(
      transportMode: _mode,
      ageBand: _band,
    );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l.t('common.save'))));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final name = state.user?.displayName.isNotEmpty == true
            ? state.user!.displayName
            : _name.text;
        final email = state.user?.email ?? _email;
        final initial = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();

        return Scaffold(
          backgroundColor: Tokens.surfaceAlt,
          body: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: DesignLayout.pagePadding(context),
                    // The mockup leaves line-height at `normal`, which is 1.21
                    // for Inter and 1.5 for IBM Plex Sans Arabic. Anything else
                    // makes every caption a fraction taller and drifts the whole
                    // form off the mockup's 14 px rhythm.
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        height:
                            Localizations.localeOf(context).languageCode == 'ar'
                                ? 1.5
                                : 1.21,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ---- header -----------------------------------
                          Row(
                            children: [
                              _BackChip(
                                semantic: l.t('common.back'),
                                onTap: () => context.pop(),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                // The mockup centres the title's 29.06 px line
                                // box on the 50 px row; Flutter's rounded 29 px
                                // box starts half a pixel higher.
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    top: 0.5,
                                  ),
                                  child: Text(
                                    l.t('profile.title'),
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
                          const SizedBox(height: 14),
                          // ---- avatar -----------------------------------
                          Row(
                            children: [
                              SizedBox(
                                width: 72,
                                height: 72,
                                child: Stack(
                                  // Mockup: `box-shadow: 0 10px 24px
                                  // rgba(43,89,217,.25)`, which spills outside
                                  // the avatar.
                                  clipBehavior: Clip.none,
                                  children: [
                                    _SoftDiscGlow(
                                      diameter: 72,
                                      blur: 24,
                                      offsetY: 10,
                                      color: Tokens.primary.withValues(
                                        alpha: 0.25,
                                      ),
                                      area: 72,
                                    ),
                                    Container(
                                      decoration: const BoxDecoration(
                                        color: Tokens.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        initial,
                                        style: const TextStyle(
                                          fontSize: 30,
                                          fontWeight: FontWeight.w700,
                                          color: Tokens.surface,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: Tokens.ink,
                                      ),
                                    ).shifted(_avatarNameShift),
                                    const SizedBox(height: 2),
                                    Text(
                                      l.t('profile.photo'),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Tokens.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // ---- name -------------------------------------
                          const _SectionCaption(
                            'profile.nameLabel',
                            shift: _captionShift,
                          ),
                          const SizedBox(height: 6 - _captionSlack),
                          _PlainInput(controller: _name, textDirection: null),
                          const SizedBox(height: 14),
                          // ---- email ------------------------------------
                          const _SectionCaption(
                            'profile.emailLabel',
                            shift: _captionShift,
                          ),
                          const SizedBox(height: 6 - _captionSlack),
                          _PlainInput(
                            initialValue: email,
                            textDirection: TextDirection.ltr,
                            shift: _inputTextShift,
                            readOnly: true,
                          ),
                          const SizedBox(height: 14),
                          // ---- travel mode ------------------------------
                          const _SectionCaption(
                            'profile.travel',
                            shift: _caption3Shift,
                          ),
                          // The mockup puts the caption and the chip row in the page
                          // flow, so the gap between them is the page gap (14).
                          const SizedBox(height: 14 - _captionSlack),
                          Row(
                            children: [
                              for (var i = 0; i < _modes.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: _ModeChip(
                                    label: l.t(_modeKeys[_modes[i]]!),
                                    selected: _mode == _modes[i],
                                    onTap: () =>
                                        setState(() => _mode = _modes[i]),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 14),
                          // ---- age group --------------------------------
                          const _SectionCaption(
                            'profile.age',
                            shift: _caption3Shift,
                          ),
                          const SizedBox(height: 14 - _captionSlack),
                          Row(
                            children: [
                              for (var i = 0; i < _ageChips.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: _AgeChip(
                                    label: l.t(_ageChips[i].$1),
                                    shift: _ageLabelShift,
                                    selected: _ageChips[i].$3.contains(_band),
                                    onTap: () => setState(
                                      () => _band = _ageChips[i].$2,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 14),
                          // ---- privacy note -----------------------------
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Tokens.primaryTint2,
                              borderRadius: BorderRadius.circular(Tokens.r2xl),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 2),
                                  child: Icon(
                                    Icons.lock_outline_rounded,
                                    size: 18,
                                    color: Tokens.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l.t('profile.why'),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.5,
                                      color: Tokens.slateBlue,
                                    ),
                                  ).shifted(_noteShift),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(height: 14),
                          // ---- save -------------------------------------
                          SizedBox(
                            height: 58,
                            child: FilledButton(
                              onPressed: _save,
                              style: FilledButton.styleFrom(
                                backgroundColor: Tokens.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    Tokens.r2xl,
                                  ),
                                ),
                              ),
                              child: Text(
                                l.t('common.save'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: Tokens.surface,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------------
// Widgets below mirror the mockup markup one-to-one.
// ---------------------------------------------------------------------------------

/// White chip with the back chevron (mirrored in Arabic).
///
/// The mockup sizes it 48 × 48 with `box-sizing: content-box`, so the border
/// sits *outside* those 48 px and the chip occupies 50 × 50 in the row.
class _BackChip extends StatelessWidget {
  const _BackChip({required this.semantic, required this.onTap});

  final String semantic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      label: semantic,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          child: Transform.scale(
            scaleX: rtl ? -1 : 1,
            child: const Center(
              child: SizedBox.square(
                dimension: 20,
                child: CustomPaint(painter: _ChevronPainter()),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The mockup's back arrow is an SVG, not a Material icon:
/// `<svg width=20 height=20 viewBox="0 0 24 24" stroke-width="2.4"
/// stroke-linecap="round"><path d="M15 18 9 12l6-6"/></svg>`. Material's
/// [Icons.chevron_left_rounded] is 15 px of ink wide where the mockup draws 7, so
/// it is stroked here at the mockup's own geometry.
class _ChevronPainter extends CustomPainter {
  const _ChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 20/24: the SVG's viewBox scaled into the 20 px icon box.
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

/// The `.sec` caption above each field: 13 / w600 / #8A94A6, 6px side padding.
class _SectionCaption extends StatelessWidget {
  const _SectionCaption(this.keyName, {this.shift = 0});

  final String keyName;

  /// Paint-only baseline correction, see `_ageLabelShift`.
  final double shift;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        AppLocalizations.of(context).t(keyName),
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Tokens.subtle,
        ),
      ).shifted(shift),
    );
  }
}

/// Shifts a text run's paint by [dy] without touching its layout.
extension on Widget {
  Widget shifted(double dy) => dy == 0
      ? this
      : Transform.translate(offset: Offset(0, dy), child: this);
}

/// 54-tall plain input: 16 radius, 1.5px #D5DBE5 border, white.
class _PlainInput extends StatelessWidget {
  const _PlainInput({
    this.controller,
    this.initialValue,
    this.textDirection,
    this.shift = 0,
    this.readOnly = false,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final TextDirection? textDirection;

  /// Paint-only baseline correction, see `_ageLabelShift`.
  final double shift;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.rXl),
        border: Border.all(color: Tokens.lineStrong, width: 1.5),
      ),
      child: TextFormField(
        controller: controller,
        initialValue: controller == null ? initialValue : null,
        textDirection: textDirection,
        readOnly: readOnly,
        textAlign: TextAlign.start,
        style: TextStyle(
          fontSize: 16,
          color: Tokens.ink,
          fontFamily:
              textDirection == TextDirection.ltr ? Tokens.fontLatin : null,
        ),
        cursorColor: Tokens.primary,
        // The mockup input is a bare 54 px box with its own border; the app theme
        // draws a filled OutlineInputBorder and a 16 px content padding on top of
        // that, which would inset the text by 36 px and paint a second border.
        decoration: const InputDecoration(
          isCollapsed: true,
          filled: false,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
        ),
      ).shifted(shift),
    );
  }
}

/// 50-tall travel-mode chip: 14 radius, 2px border, 13px label.
class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Tokens.primaryTint2 : Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.rLg),
          border: Border.all(
            color: selected ? Tokens.primary : Tokens.line,
            width: 2,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Tokens.primary : Tokens.ink,
          ),
        ),
      ),
    );
  }
}

/// 50-tall age chip: 14 radius, 2px border, 14px label.
class _AgeChip extends StatelessWidget {
  const _AgeChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.shift = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Paint-only baseline correction, see `_ageLabelShift`.
  final double shift;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Tokens.primaryTint2 : Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.rLg),
          border: Border.all(
            color: selected ? Tokens.primary : Tokens.line,
            width: 2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? Tokens.primary : Tokens.ink,
          ),
        ).shifted(shift),
      ),
    );
  }
}

/// A soft drop shadow behind a disc, drawn as a radial gradient.
///
/// The mockups express these glows as CSS `box-shadow` (a Gaussian blur of the
/// disc). Flutter's `BoxShadow` reproduces that on a device, but the software
/// renderer the design harness uses ignores the blur mask filter and paints a
/// hard disc instead, which is nothing like the design. Sampling the same
/// Gaussian into a gradient looks identical on both.
class _SoftDiscGlow extends StatelessWidget {
  const _SoftDiscGlow({
    required this.diameter,
    required this.blur,
    required this.offsetY,
    required this.color,
    required this.area,
  });

  /// Diameter of the disc that casts the shadow, in design pixels.
  final double diameter;

  /// CSS blur radius (its standard deviation is half of it).
  final double blur;
  final double offsetY;
  final Color color;

  /// Side of the square the shadow lives in, so it can be centred on the disc.
  final double area;

  @override
  Widget build(BuildContext context) {
    final radius = diameter / 2;
    final sigma = blur / 2;
    final extent = radius + 3 * sigma;
    final side = extent * 2;
    const steps = 14;
    final colors = <Color>[];
    final stops = <double>[];
    for (var i = 0; i <= steps; i++) {
      final distance = extent * i / steps;
      // Fraction of the disc's opacity still in shadow at this distance.
      final coverage =
          0.5 * (1 + _erf((radius - distance) / (sigma * 1.41421356)));
      colors.add(color.withValues(alpha: color.a * coverage));
      stops.add(i / steps);
    }
    return Positioned(
      left: (area - side) / 2,
      top: (area - side) / 2 + offsetY,
      width: side,
      height: side,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: colors, stops: stops),
        ),
      ),
    );
  }
}

/// Abramowitz & Stegun 7.1.26 — plenty for an antialiased glow.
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
