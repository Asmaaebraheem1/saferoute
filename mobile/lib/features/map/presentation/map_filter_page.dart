import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/widgets/design_frame.dart';
import 'bloc/map_bloc.dart';

// The hhea ascent/descent pair of each family — the ratio CSS lays an inline box out with.
const double _interAscent = 0.96875;
const double _interDescent = 0.2412109375;
const double _plexAscent = 1.085;
const double _plexDescent = 0.415;

/// The line box CSS gives a text run whose `line-height` is `normal`.
///
/// The mockups never set `line-height`, so a label is exactly Chrome's
/// `round(ascent x size) + round(descent x size)` box — 19 px at 15 px Inter, 24 px at 16 px
/// IBM Plex Sans Arabic — not the box Flutter derives from the same font (it rounds the sum
/// instead of each half, and counts the OS/2 win metrics rather than hhea). The half-pixel
/// lands on a different baseline and shifts every block below it, so the height is pinned
/// with a forced strut: `TextStyle.height` alone can never go below the font's own line box.
StrutStyle _cssStrut(BuildContext context, double size) {
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  final ascent = arabic ? _plexAscent : _interAscent;
  final descent = arabic ? _plexDescent : _interDescent;
  // Chrome takes `round(ascent + descent)` for the line box and `round(ascent)` for the
  // baseline; rounding each half separately is a pixel too tall at 16 px.
  final line = ((ascent + descent) * size).round();
  return StrutStyle(
    fontFamily: Tokens.fontFor(Localizations.localeOf(context).languageCode),
    fontSize: size,
    height: line / size,
    forceStrutHeight: true,
  );
}

/// Map filter — port of `screens/en/Filter.dc.html` at the same coordinates and sizes.
class MapFilterPage extends StatelessWidget {
  const MapFilterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MapBloc(
        ServiceLocator.instance.hotspotsRepository,
        ServiceLocator.instance.preferences,
      )..add(const MapStarted()),
      child: const _FilterView(),
    );
  }
}

class _FilterView extends StatefulWidget {
  const _FilterView();

  @override
  State<_FilterView> createState() => _FilterViewState();
}

class _FilterViewState extends State<_FilterView> {
  int _mode = 0;
  int _when = 0;
  bool _serious = false;

  static const List<String> _modeKeys = [
    'car',
    'motorcycle',
    'bicycle',
    'walking',
  ];

  static const List<String> _whenKeys = ['any', 'night', 'rain'];

  @override
  void initState() {
    super.initState();
    // The saved choices drive the map, so the screen opens on what is applied.
    final preferences = ServiceLocator.instance.preferences;
    _mode = _modeKeys.indexOf(preferences.filterMode);
    if (_mode < 0) _mode = 0;
    _when = _whenKeys.indexOf(preferences.filterWhen);
    if (_when < 0) _when = 0;
    _serious = preferences.filterSerious;
  }

  Future<void> _apply() async {
    await ServiceLocator.instance.preferences.saveFilter(
      mode: _modeKeys[_mode],
      when: _whenKeys[_when],
      serious: _serious,
    );
    if (mounted) context.pop();
  }

  /// The mockup's inline `<svg>` bodies (24 × 24, stroke 2, round joins) for the four modes.
  /// Material's equivalents are on a different grid and stroke weight, which shows up as a
  /// halo of wrong pixels around every icon.
  static const List<String> _modePaths = [
    '<path d="M3 14l2-6h14l2 6M3 14v4h2v-2h14v2h2v-4M3 14h18"/>',
    '<path d="M2 17 a3 3 0 1 0 6 0 a3 3 0 1 0 -6 0M16 17 a3 3 0 1 0 6 0 '
        'a3 3 0 1 0 -6 0M5 17h6l3-6h3M14 11l-2-3h-2"/>',
    '<path d="M2 17 a3.5 3.5 0 1 0 7 0 a3.5 3.5 0 1 0 -7 0M15 17 a3.5 3.5 0 1 0 7 0 '
        'a3.5 3.5 0 1 0 -7 0M5.5 17 9 9h6l3.5 8M9 9l3 8"/>',
    '<path d="M11.4 4.5 a1.6 1.6 0 1 0 3.2 0 a1.6 1.6 0 1 0 -3.2 0M10 21l2-7-3-3 '
        '2-4 3 2 3 1M12 14l3 3v4"/>',
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    // "On foot" in this mockup — the transport pickers on Setup/Signup say "Walking".
    final modes = [
      for (final key in _modeKeys)
        key == 'walking' ? l.t('filter.mode.walking') : l.transport(key),
    ];
    final whens = [
      l.t('filter.when.any'),
      l.t('filter.when.night'),
      l.t('filter.when.rain'),
    ];
    final summary = [
      modes[_mode],
      whens[_when],
      _serious ? l.t('filter.summary.serious') : l.t('filter.summary.all'),
    ].join(' · ');

    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: BlocBuilder<MapBloc, MapState>(
        builder: (context, state) {
          final busy = state.status == MapStatus.loading;
          return DesignFrame(
            child: Padding(
              padding: DesignLayout.pagePadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ---- back + title ----------------------------------------
                  Row(
                    children: [
                      _BackButton(onTap: () => context.pop()),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l.t('filter.title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: Tokens.ink,
                          ),
                          strutStyle: _cssStrut(context, 24),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ---- who is travelling -----------------------------------
                  _SectionLabel(text: l.t('filter.who')),
                  const SizedBox(height: 16),
                  for (var row = 0; row < 2; row++) ...[
                    if (row > 0) const SizedBox(height: 10),
                    Row(
                      children: [
                        for (var col = 0; col < 2; col++) ...[
                          if (col > 0) const SizedBox(width: 10),
                          Expanded(
                            // `grid-template-columns: 1fr 1fr` resolves against each
                            // column's min-content width, and the English "Motorbike"
                            // tile needs 4px more than half, so the mockup's columns are
                            // 168 / 172 in English and an even 170 / 170 in Arabic.
                            flex: arabic ? 1 : (col == 0 ? 168 : 172),
                            child: _ModeTile(
                              iconPath: _modePaths[row * 2 + col],
                              label: modes[row * 2 + col],
                              selected: _mode == row * 2 + col,
                              onTap: () =>
                                  setState(() => _mode = row * 2 + col),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),

                  // ---- when ------------------------------------------------
                  _SectionLabel(text: l.t('filter.when')),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (var i = 0; i < whens.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _WhenButton(
                            label: whens[i],
                            selected: _when == i,
                            onTap: () => setState(() => _when = i),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ---- serious only ----------------------------------------
                  _SeriousToggle(
                    title: l.t('filter.serious'),
                    note: l.t('filter.serious.note'),
                    value: _serious,
                    onTap: () => setState(() => _serious = !_serious),
                  ),
                  const SizedBox(height: 16),

                  // ---- summary ---------------------------------------------
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Tokens.primaryTint2,
                      borderRadius: BorderRadius.circular(Tokens.r3xl),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.t('filter.showing'),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Tokens.slateBlue,
                          ),
                          strutStyle: _cssStrut(context, 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          summary,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Tokens.navy,
                          ),
                          strutStyle: _cssStrut(context, 16),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),

                  // ---- reset + apply ---------------------------------------
                  // The mockup's reset is a <button> whose 6px side padding and 1px border
                  // do not grow, so the flex line splits 122 / 218, not the 1 : 2 the
                  // `flex:1` / `flex:2` declarations suggest.
                  Row(
                    children: [
                      Expanded(
                        flex: 122,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _mode = 0;
                            _when = 0;
                            _serious = false;
                          }),
                          child: Container(
                            height: 58,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Tokens.surface,
                              borderRadius: BorderRadius.circular(Tokens.r2xl),
                              border: Border.all(color: Tokens.lineStrong),
                            ),
                            child: Text(
                              l.t('filter.reset'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Tokens.ink,
                              ),
                              strutStyle: _cssStrut(context, 16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 218,
                        child: GestureDetector(
                          onTap: busy ? null : _apply,
                          child: Container(
                            height: 58,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color:
                                  busy ? Tokens.primaryLight : Tokens.primary,
                              borderRadius: BorderRadius.circular(Tokens.r2xl),
                            ),
                            child: Text(
                              l.t('filter.apply'),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: Tokens.surface,
                              ),
                              strutStyle: _cssStrut(context, 17),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------------
// Widgets below mirror the mockup markup one-to-one (size, radius, colour, shadow).
// ---------------------------------------------------------------------------------

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The mockup is `<a style="width:48px;height:48px;border:1px solid">` — an anchor, so
    // it is content-box: the painted box is 50 x 50 and the chevron sits in the middle of
    // that, which is what pushes the title 2px right and the whole column 2px down.
    return Semantics(
      label: AppLocalizations.of(context).t('common.back'),
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          // The mockup mirrors the chevron in Arabic (`transform:scaleX(-1)`).
          child: SizedBox(
            width: 20,
            height: 20,
            child: SvgPicture.string(
              '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" '
              'viewBox="0 0 24 24" fill="none" stroke="#0F1B2D" stroke-width="2.4" '
              'stroke-linecap="round">'
              '<path d="${Directionality.of(context) == TextDirection.rtl ? 'M9 6l6 6-6 6' : 'M15 18 9 12l6-6'}"/>'
              '</svg>',
            ),
          ),
        ),
      ),
    );
  }
}

/// A text block pinned to the mockup's own line box.
///
/// Chrome's `line-height: normal` box is `(ascent + descent) * size` — 15.73 at 13 px Inter —
/// while Flutter rounds it to a whole pixel. Pinning the height keeps every block below on
/// the mockup's (fractional) grid instead of drifting half a pixel per label.
class _CssLine extends StatelessWidget {
  const _CssLine({required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final ratio =
        (arabic ? _plexAscent + _plexDescent : _interAscent + _interDescent);
    return SizedBox(
      height: size * ratio,
      child: Align(alignment: AlignmentDirectional.topStart, child: child),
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
      child: _CssLine(
        size: 13,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Tokens.subtle,
          ),
          strutStyle: _cssStrut(context, 13),
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.iconPath,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// The mockup's inline `<svg>` body for this mode.
  final String iconPath;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 84,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? Tokens.primaryTint2 : Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r3xl),
          border: Border.all(
            color: selected ? Tokens.primary : Tokens.line,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? Tokens.primary : Tokens.primaryTint,
                borderRadius: BorderRadius.circular(Tokens.rLg),
              ),
              child: _ModeIcon(
                path: iconPath,
                colour: selected ? Tokens.surface : Tokens.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                // The mockup's label is a flex item whose min-content width is the whole
                // word, so "Motorbike" overflows the 78px slot instead of wrapping.
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Tokens.ink,
                ),
                strutStyle: _cssStrut(context, 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A mockup `<svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor"
/// stroke-width="2" stroke-linecap="round" stroke-linejoin="round">` icon.
class _ModeIcon extends StatelessWidget {
  const _ModeIcon({required this.path, required this.colour});

  final String path;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final hex =
        '#${(colour.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return SizedBox(
      width: 24,
      height: 24,
      child: SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" '
        'viewBox="0 0 24 24" fill="none" stroke="$hex" stroke-width="2" '
        'stroke-linecap="round" stroke-linejoin="round">$path</svg>',
        width: 24,
        height: 24,
      ),
    );
  }
}

class _WhenButton extends StatelessWidget {
  const _WhenButton({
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
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Tokens.primaryTint2 : Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.rXl),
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
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: selected ? Tokens.primary : Tokens.ink,
          ),
          strutStyle: _cssStrut(context, 15),
        ),
      ),
    );
  }
}

class _SeriousToggle extends StatelessWidget {
  const _SeriousToggle({
    required this.title,
    required this.note,
    required this.value,
    required this.onTap,
  });

  final String title;
  final String note;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r3xl),
          border: Border.all(color: Tokens.line),
        ),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Tokens.ink,
                      ),
                      strutStyle: _cssStrut(context, 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      note,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Tokens.muted,
                      ),
                      strutStyle: _cssStrut(context, 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            // mockup: 52 × 32 track, 3px inner padding, 26px knob
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 52,
              height: 32,
              padding: const EdgeInsets.all(3),
              alignment: value
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: value ? Tokens.primary : Tokens.lineStrong,
                borderRadius: BorderRadius.circular(Tokens.r99),
              ),
              child: Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  color: Tokens.surface,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
