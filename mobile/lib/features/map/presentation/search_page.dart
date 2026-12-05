import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/utils/risk.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/design_frame.dart';
import '../../../core/utils/formatters.dart';
import '../../saved/domain/saved_place.dart';
import '../domain/area.dart';

/// Search place — port of `screens/en/Search.dc.html` at the same coordinates and sizes.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  List<Area> _results = const [];
  List<Area> _areas = const [];
  List<SavedPlace> _saved = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _search('');
    _loadSaved();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    if (!ServiceLocator.instance.preferences.isLoggedIn) return;
    try {
      final places = await ServiceLocator.instance.savedRepository.list();
      if (!mounted) return;
      setState(() => _saved = places.take(2).toList());
    } on ApiException {
      // The saved block simply stays hidden when it cannot be loaded.
    }
  }

  Future<void> _search(String query) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final areas = await ServiceLocator.instance.hotspotsRepository.areas(
        query: query,
      );
      if (!mounted) return;
      final sorted = [...areas]..sort(
          (a, b) => (b.worstRiskIndex ?? 0).compareTo(a.worstRiskIndex ?? 0),
        );
      setState(() {
        _results = sorted;
        _areas = areas;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _backToMap() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Tokens.surface,
      body: DesignFrame(
        child: Padding(
          padding: DesignLayout.pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- back + search field -------------------------------------
              Row(
                children: [
                  _BackButton(onTap: _backToMap),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SearchField(
                      controller: _controller,
                      hint: l.t('home.search.cta'),
                      onChanged: (value) {
                        if (value.isEmpty || value.length >= 2) _search(value);
                      },
                      onSubmitted: _search,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // ---- quick actions -------------------------------------------
              _QuickRow(
                icon: _icons['location']!,
                label: l.t('search.use.location'),
                onTap: () => context.push('/check'),
              ),
              _QuickRow(
                icon: _icons['map']!,
                label: l.t('search.choose.map'),
                onTap: _backToMap,
                divider: false,
              ),
              const SizedBox(height: 22),

              // ---- saved + recent ------------------------------------------
              Expanded(child: _sections(l)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sections(AppLocalizations l) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return ErrorView(
        error: _error!,
        onRetry: () => _search(_controller.text),
      );
    }
    // The mockup stacks each section as a column with `gap: 4px`, so the rows are 4px
    // apart and the first one sits 4px under its label.
    final savedRows = <Widget>[];
    for (final place in _saved) {
      if (savedRows.isNotEmpty) savedRows.add(const SizedBox(height: 4));
      savedRows.add(_PlaceRow(
        body: _placeIconBody(place.label),
        title: place.label,
        meta: _placeSubtitle(
          place,
          _areas.where((area) => area.id == place.areaId).firstOrNull,
        ),
        onTap: () => context.push(
          '/check',
          extra: {
            'areaId': place.areaId,
            'lat': place.lat,
            'lng': place.lng,
          },
        ),
      ));
    }
    final recentRows = <Widget>[];
    for (final area in _results) {
      if (recentRows.isNotEmpty) recentRows.add(const SizedBox(height: 4));
      recentRows.add(_PlaceRow(
        body: _icons['clock'],
        title: area.name,
        meta: _distanceLabel(context, area) ?? area.region,
        band: riskBandForScore(area.worstRiskIndex ?? 0),
        onTap: () => context.push(
          '/place/${Uri.encodeComponent(area.code)}',
          extra: area,
        ),
      ));
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        if (_saved.isNotEmpty) ...[
          _SectionLabel(text: l.t('saved.title')),
          const SizedBox(height: 4),
          ...savedRows,
          const SizedBox(height: 22),
        ],
        _SectionLabel(text: l.t('search.recent')),
        const SizedBox(height: 4),
        if (_results.isEmpty)
          EmptyView(message: l.t('search.empty'))
        else
          ...recentRows,
      ],
    );
  }
}

// ---------------------------------------------------------------------------------
// Widgets below mirror the mockup markup one-to-one (size, radius, colour, shadow).
// ---------------------------------------------------------------------------------

/// The mockups' own `<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke-width="2.2"
/// stroke-linecap="round">` bodies (a 2.4 stroke for the header pair). Material's equivalents
/// sit on a different grid with a different stroke weight, which reads as a halo of wrong
/// pixels around every icon.
const Map<String, String> _icons = {
  'back': 'M15 18 9 12l6-6',
  'search': '<circle cx="11" cy="11" r="7"/><path d="m20 20-4-4"/>',
  'location':
      '<circle cx="12" cy="12" r="4"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>',
  'map':
      '<path d="m9 4-6 2v14l6-2 6 2 6-2V4l-6 2z"/><path d="M9 4v14M15 6v14"/>',
  'home':
      '<path d="M3 11 12 4l9 7v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"/>',
  'work': '<path d="M4 8h16v12H4zM9 8V5h6v3"/>',
  'clock': '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
};

/// `line-height: normal`, which is what the mockups inherit, is Chrome's
/// `round((hhea ascent + hhea descent) * size)` line box with the baseline at `ascent * size`.
/// Flutter derives a taller box from the same font, so the ratio is applied explicitly:
/// scaling the font's own ascent/descent by this factor puts the baseline back on the CSS
/// pixel and the line box within half a pixel of it.
const double _interNormal = 1.2099609375; // .96875 + .2412109375
const double _plexNormal = 1.5; // 1.085 + .415

double _normalHeight(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar'
        ? _plexNormal
        : _interNormal;

/// The mockup gives each saved place the icon that matches its label.
String? _placeIconBody(String label) {
  final text = label.toLowerCase();
  bool has(List<String> words) => words.any(text.contains);
  if (has(const ['home', 'house', 'منزل', 'بيت'])) return _icons['home'];
  if (has(const ['work', 'office', 'عمل', 'مكتب'])) return _icons['work'];
  return null;
}

/// The distance the mockup prints under a search result, when the API returns one.
String? _distanceLabel(BuildContext context, Area area) {
  final km = area.distanceKm;
  if (km == null) return null;
  final value = formatDistance(km).replaceAll(' km', '');
  return AppLocalizations.of(context).t('common.km', {'value': value});
}

/// Second line of a saved place: the API's address, else the area it sits in, else its
/// coordinates. Never an invented street.
String _placeSubtitle(SavedPlace place, Area? area) {
  final address = place.address;
  if (address != null && address.isNotEmpty) return address;
  if (area != null && area.name.isNotEmpty) return area.name;
  return '${place.lat.toStringAsFixed(4)}, ${place.lng.toStringAsFixed(4)}';
}

/// One `<svg>` of the mockup, drawn at `size` (the mockups scale a 24-unit viewBox to 20).
class _DesignIcon extends StatelessWidget {
  const _DesignIcon({
    required this.body,
    required this.colour,
    this.strokeWidth = 2.2,
  });

  final String body;
  final Color colour;
  final double strokeWidth;

  /// The mockups scale a 24-unit viewBox into a 20px box.
  static const double size = 20;

  @override
  Widget build(BuildContext context) {
    final hex =
        '#${(colour.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" width="$size" height="$size" '
        'viewBox="0 0 24 24" fill="none" stroke="$hex" '
        'stroke-width="$strokeWidth" stroke-linecap="round">$body</svg>',
        width: size,
        height: size,
      ),
    );
  }
}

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
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Tokens.fillQuiet,
            borderRadius: BorderRadius.circular(Tokens.rXl),
          ),
          alignment: Alignment.center,
          // The mockup mirrors the chevron in Arabic (`transform:scaleX(-1)`).
          child: Directionality.of(context) == TextDirection.rtl
              ? Transform.flip(
                  flipX: true,
                  child: _DesignIcon(
                    body: _icons['back']!,
                    colour: Tokens.ink,
                    strokeWidth: 2.4,
                  ),
                )
              : _DesignIcon(
                  body: _icons['back']!,
                  colour: Tokens.ink,
                  strokeWidth: 2.4,
                ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Tokens.rXl),
        border: Border.all(color: Tokens.primary, width: 2),
      ),
      child: Row(
        children: [
          _DesignIcon(
            body: _icons['search']!,
            colour: Tokens.primary,
            strokeWidth: 2.4,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(
                fontSize: 16,
                height: _normalHeight(context),
                color: Tokens.ink,
              ),
              // The field is only the blue rounded frame the mockup draws, so none of the
              // theme's own (focus) outlines may paint inside it.
              decoration: InputDecoration(
                isCollapsed: true,
                // The mockup's `<input>` keeps the browser's default 1px 2px padding.
                contentPadding: const EdgeInsets.only(left: 2),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: hint,
                // The mockup's placeholder is the browser default grey.
                hintStyle: TextStyle(
                  fontSize: 16,
                  height: _normalHeight(context),
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF757575),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickRow extends StatelessWidget {
  const _QuickRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.divider = true,
  });

  /// The mockup's inline `<svg>` body for this row.
  final String icon;
  final String label;
  final VoidCallback onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        // Mockup: `min-height:68px` plus a 1px bottom border (content-box) => 69, and 68
        // where the mockup drops the border.
        height: divider ? 69 : 68,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          border: divider
              ? const Border(bottom: BorderSide(color: Tokens.lineSoft))
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Tokens.primaryTint3,
                borderRadius: BorderRadius.circular(Tokens.rLg),
              ),
              alignment: Alignment.center,
              child: _DesignIcon(body: icon, colour: Tokens.primary),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontSize: 16,
                height: _normalHeight(context),
                fontWeight: FontWeight.w600,
                color: Tokens.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A text block pinned to the mockup's own line box.
///
/// Chrome's `line-height: normal` box is `(ascent + descent) * size` — 15.73 at 13px Inter —
/// while Flutter rounds it to a whole pixel. Pinning the height keeps every block below on
/// the mockup's (fractional) grid instead of drifting half a pixel per label.
class _CssLine extends StatelessWidget {
  const _CssLine({required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size * _normalHeight(context),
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
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: _CssLine(
        size: 13,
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
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.body,
    required this.title,
    required this.meta,
    required this.onTap,
    this.band,
  });

  /// The mockup's inline `<svg>` body, when the mockup draws this row's icon itself.
  final String? body;
  final String title;
  final String meta;
  final VoidCallback onTap;

  /// Risk band of a search result; saved places have no band and show no dot.
  final String? band;

  @override
  Widget build(BuildContext context) {
    final normal = _normalHeight(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        // Mockup: `min-height:68px` plus a 1px bottom border (content-box) => 69.
        height: 69,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Tokens.lineSoft)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Tokens.fillQuiet,
                borderRadius: BorderRadius.circular(Tokens.rLg),
              ),
              alignment: Alignment.center,
              // Saved places the mockup does not show fall back to the app's own icon.
              child: body == null
                  ? const Icon(Icons.bookmark_border_rounded,
                      size: 20, color: Tokens.body)
                  : _DesignIcon(body: body!, colour: Tokens.body),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: normal,
                      fontWeight: FontWeight.w600,
                      color: Tokens.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: normal,
                      color: Tokens.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (band != null) ...[
              const SizedBox(width: 14),
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: Tokens.bandColor(band!),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
