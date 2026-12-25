import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/location/location_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/design_layout.dart';
import '../../../core/utils/risk.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/design_frame.dart';
import '../../map/domain/area.dart';
import '../../saved/domain/saved_place.dart';
import '../../trips/domain/trip.dart';

/// Saved places + trips — port of `screens/en/Saved.dc.html`.
class SavedPage extends StatefulWidget {
  const SavedPage({super.key});

  @override
  State<SavedPage> createState() => _SavedPageState();
}

class _SavedPageState extends State<SavedPage> {
  int _index = 0;
  List<SavedPlace> _places = const [];
  List<Trip> _trips = const [];
  Map<int, Area> _areaById = const {};
  bool _loading = true;

  /// Set when the API rejects the read (`401`), which is what a signed-out user
  /// gets. The mockup has no signed-out variant, so the login prompt is only
  /// shown as the fallback when there is nothing to list.
  bool _needsSignIn = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final places = await ServiceLocator.instance.savedRepository.list();
      final trips = await ServiceLocator.instance.tripsRepository.list();
      final areas = await ServiceLocator.instance.hotspotsRepository.areas();
      if (!mounted) return;
      setState(() {
        _places = places;
        _trips = trips;
        _areaById = {for (final area in areas) area.id: area};
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _needsSignIn = error.isUnauthorized;
      });
    }
  }

  Future<void> _addPlace() async {
    final areas = _areaById.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final input = await showDialog<_PlaceInput>(
      context: context,
      builder: (context) => _AddPlaceDialog(areas: areas),
    );
    if (input == null || !mounted) return;
    try {
      await ServiceLocator.instance.savedRepository.create(
        label: input.label,
        lat: input.lat,
        lng: input.lng,
        areaId: input.areaId,
      );
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _removePlace(SavedPlace place) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(place.label),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.t('saved.remove')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ServiceLocator.instance.savedRepository.delete(place.id);
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _openTrip(Trip trip) async {
    final locale = Localizations.localeOf(context).languageCode;
    final summary = await ServiceLocator.instance.tripsRepository.summary(
      trip.id,
      locale: locale,
    );
    if (!mounted) return;
    await context.push('/summary', extra: {'tripId': summary.tripId});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Tokens.surfaceAlt,
      body: DesignFrame(
        child: Padding(
          padding: DesignLayout.pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- back + title -------------------------------------------
              Row(
                children: [
                  _BackButton(onTap: _back),
                  const SizedBox(width: 12),
                  Text(
                    l.t('saved.title'),
                    style: TextStyle(
                      fontSize: 24,
                      height: _normalHeight(context),
                      fontWeight: FontWeight.w700,
                      color: Tokens.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ---- places / trips segmented control -----------------------
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Tokens.fillTint,
                  borderRadius: BorderRadius.circular(Tokens.rXl),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SegmentButton(
                        label: l.t('saved.places'),
                        selected: _index == 0,
                        onTap: () => setState(() => _index = 0),
                      ),
                    ),
                    Expanded(
                      child: _SegmentButton(
                        label: l.t('saved.trips'),
                        selected: _index == 1,
                        onTap: () => setState(() => _index = 1),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ---- list ---------------------------------------------------
              Expanded(child: _content(l)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(AppLocalizations l) {
    if (_needsSignIn) {
      return EmptyView(
        message: l.t('auth.login.subtitle'),
        action: FilledButton(
          onPressed: () => context.push('/login'),
          child: Text(l.t('auth.login.action')),
        ),
      );
    }
    if (_loading) return const LoadingView();

    if (_index == 0) {
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          if (_places.isEmpty)
            EmptyView(
              message: l.t('saved.empty'),
              icon: Icons.bookmark_border_rounded,
            )
          else
            for (var i = 0; i < _places.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _PlaceItem(
                place: _places[i],
                subtitle: _placeSubtitle(
                  _places[i],
                  _areaById[_places[i].areaId],
                ),
                band: _places[i].areaId == null
                    ? null
                    : riskBandForScore(
                        _areaById[_places[i].areaId]?.worstRiskIndex ?? 0,
                      ),
                onTap: () => context.push(
                  '/check',
                  extra: {
                    'areaId': _places[i].areaId,
                    'lat': _places[i].lat,
                    'lng': _places[i].lng,
                  },
                ),
                onLongPress: () => _removePlace(_places[i]),
              ),
            ],
          const SizedBox(height: 10),
          _AddPlaceButton(label: l.t('saved.addCta'), onTap: _addPlace),
        ],
      );
    }

    if (_trips.isEmpty) {
      return EmptyView(
        message: l.t('saved.empty'),
        icon: Icons.alt_route_rounded,
      );
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (var i = 0; i < _trips.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _TripItem(
            trip: _trips[i],
            onTap: () => _openTrip(_trips[i]),
          ),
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

/// The mockups leave `line-height` at `normal` (the font's own line box, ~1.21 for Inter
/// and ~1.55 for IBM Plex Sans Arabic). The inherited default is taller, which grows every
/// card by a couple of pixels, so the pages set it explicitly.
double _normalHeight(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar' ? 1.55 : 1.211;

/// The mockup gives each saved place the icon that matches its label; anything the app
/// does not recognise keeps the bookmark.
IconData _placeIcon(String label) {
  final text = label.toLowerCase();
  bool has(List<String> words) => words.any(text.contains);
  if (has(const ['home', 'house', 'منزل', 'بيت'])) return Icons.home_outlined;
  if (has(const ['work', 'office', 'عمل', 'مكتب'])) {
    return Icons.work_outline_rounded;
  }
  if (has(const ['school', 'مدرسة', 'المدرسة'])) return Icons.school_outlined;
  return Icons.bookmark_border_rounded;
}

/// Second line of a saved place: the API's address when it has one, otherwise the area the
/// place sits in, otherwise its coordinates. Never an invented street.
String _placeSubtitle(SavedPlace place, Area? area) {
  final address = place.address;
  if (address != null && address.isNotEmpty) return address;
  if (area != null && area.name.isNotEmpty) return area.name;
  // LTR isolate keeps the decimal signs/comma in order inside RTL text.
  return '\u2066${place.lat.toStringAsFixed(4)}, ${place.lng.toStringAsFixed(4)}\u2069';
}

class _PlaceInput {
  const _PlaceInput({
    required this.label,
    required this.lat,
    required this.lng,
    this.areaId,
  });

  final String label;
  final double lat;
  final double lng;
  final int? areaId;
}

/// Asks for a place name and either an area from the list or the device GPS.
class _AddPlaceDialog extends StatefulWidget {
  const _AddPlaceDialog({required this.areas});

  final List<Area> areas;

  @override
  State<_AddPlaceDialog> createState() => _AddPlaceDialogState();
}

class _AddPlaceDialogState extends State<_AddPlaceDialog> {
  final _label = TextEditingController();
  int? _areaId;
  DeviceLocation? _position;
  bool _locating = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Area? _area(int? id) {
    for (final area in widget.areas) {
      if (area.id == id) return area;
    }
    return null;
  }

  Future<void> _useLocation() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    final pos = await ServiceLocator.instance.locationService.current();
    if (!mounted) return;
    if (pos == null) {
      setState(() {
        _locating = false;
        _error = AppLocalizations.of(context).t('saved.add.location.failed');
      });
      return;
    }
    int? nearestId;
    var best = double.infinity;
    for (final area in widget.areas) {
      final d = (area.lat - pos.lat) * (area.lat - pos.lat) +
          (area.lng - pos.lng) * (area.lng - pos.lng);
      if (d < best) {
        best = d;
        nearestId = area.id;
      }
    }
    setState(() {
      _position = pos;
      _areaId = nearestId;
      _locating = false;
      _error = null;
    });
  }

  void _save() {
    final l = AppLocalizations.of(context);
    final label = _label.text.trim();
    if (label.isEmpty) {
      setState(() => _error = l.t('saved.add.error'));
      return;
    }
    final area = _area(_areaId);
    final position = _position;
    if (position != null) {
      Navigator.pop(
        context,
        _PlaceInput(
          label: label,
          lat: position.lat,
          lng: position.lng,
          areaId: area?.id,
        ),
      );
      return;
    }
    if (area != null) {
      Navigator.pop(
        context,
        _PlaceInput(
          label: label,
          lat: area.lat,
          lng: area.lng,
          areaId: area.id,
        ),
      );
      return;
    }
    setState(() => _error = l.t('saved.add.error'));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.t('saved.add')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _label,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: l.t('saved.add.label')),
            ),
            const SizedBox(height: 12),
            InputDecorator(
              decoration: InputDecoration(
                labelText: l.t('saved.add.area'),
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _areaId,
                  isExpanded: true,
                  hint: Text(l.t('saved.add.area')),
                  items: [
                    for (final area in widget.areas)
                      DropdownMenuItem(
                        value: area.id,
                        child: Text(
                          area.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _areaId = value;
                    _position = null;
                    _error = null;
                  }),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _locating ? null : _useLocation,
              icon: _locating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded, size: 18),
              label: Text(l.t('saved.add.use.location')),
            ),
            if (_position != null) ...[
              const SizedBox(height: 8),
              Text(
                l.t('saved.add.location.ready'),
                style: const TextStyle(fontSize: 12, color: Tokens.primary),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(fontSize: 12, color: Tokens.dangerInk),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.t('common.cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(l.t('common.save'))),
      ],
    );
  }
}

/// `Today`-style meta line: `d/M · transport`.
String _tripMeta(AppLocalizations l, Trip trip) {
  final stamp = DateTime.tryParse(trip.startedAt ?? trip.createdAt ?? '');
  final date = stamp == null ? '' : '${stamp.day}/${stamp.month}';
  final mode = l.transport(trip.transportMode);
  return date.isEmpty ? mode : '$date · $mode';
}

Color _bandDot(String band) => switch (band) {
      'danger' => Tokens.danger,
      'caution' => Tokens.caution,
      _ => Tokens.safe,
    };

({Color tint, Color ink}) _bandTone(String band) => switch (band) {
      'danger' => (tint: Tokens.dangerTint, ink: Tokens.dangerInk),
      'caution' => (tint: Tokens.cautionTint, ink: Tokens.cautionInk),
      _ => (tint: Tokens.safeTint, ink: Tokens.safeInk),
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
          // Mockup: `48px` plus a 1px border each side (content-box) => 50 x 50.
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Tokens.surface,
            borderRadius: BorderRadius.circular(Tokens.rXl),
            border: Border.all(color: Tokens.line),
          ),
          // The mockup mirrors the chevron in Arabic (`transform:scaleX(-1)`).
          child: Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.chevron_right_rounded
                : Icons.chevron_left_rounded,
            size: 20,
            color: Tokens.ink,
          ),
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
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
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Tokens.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(Tokens.r13),
          boxShadow: selected ? Tokens.shadowSoft : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            height: _normalHeight(context),
            fontWeight: FontWeight.w600,
            color: selected ? Tokens.ink : Tokens.muted,
          ),
        ),
      ),
    );
  }
}

class _RiskPill extends StatelessWidget {
  const _RiskPill({required this.band});

  final String band;

  @override
  Widget build(BuildContext context) {
    final tone = _bandTone(band);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: tone.tint,
        borderRadius: BorderRadius.circular(Tokens.rPill),
      ),
      child: Text(
        AppLocalizations.of(context).riskBand(band),
        style: TextStyle(
          fontSize: 13,
          height: _normalHeight(context),
          fontWeight: FontWeight.w700,
          color: tone.ink,
        ),
      ),
    );
  }
}

class _PlaceItem extends StatelessWidget {
  const _PlaceItem({
    required this.place,
    required this.subtitle,
    required this.band,
    required this.onTap,
    required this.onLongPress,
  });

  final SavedPlace place;
  final String subtitle;
  final String? band;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.r3xl),
          border: Border.all(color: Tokens.line),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Tokens.primaryTint3,
                borderRadius: BorderRadius.circular(Tokens.rLg),
              ),
              child: Icon(
                _placeIcon(place.label),
                size: 22,
                color: Tokens.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: _normalHeight(context),
                      fontWeight: FontWeight.w700,
                      color: Tokens.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: _normalHeight(context),
                      color: Tokens.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (band != null) ...[
              const SizedBox(width: 12),
              _RiskPill(band: band!),
            ],
          ],
        ),
      ),
    );
  }
}

class _TripItem extends StatelessWidget {
  const _TripItem({required this.trip, required this.onTap});

  final Trip trip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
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
          children: [
            Container(
              width: 12,
              height: 46,
              decoration: BoxDecoration(
                color: _bandDot(trip.riskBand),
                borderRadius: BorderRadius.circular(Tokens.r9),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.t('saved.trip.label', {'id': '${trip.id}'}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: _normalHeight(context),
                      fontWeight: FontWeight.w700,
                      color: Tokens.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _tripMeta(l, trip),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: _normalHeight(context),
                      color: Tokens.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _RiskPill(band: trip.riskBand),
          ],
        ),
      ),
    );
  }
}

class _AddPlaceButton extends StatelessWidget {
  const _AddPlaceButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: const _DashedBorder(
          color: Tokens.lineCool,
          radius: Tokens.r2xl,
        ),
        child: SizedBox(
          height: 54,
          width: double.infinity,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                height: _normalHeight(context),
                fontWeight: FontWeight.w600,
                color: Tokens.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mockup: `border:2px dashed #C9D2DE` on the add-a-place button.
class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final metric in path.computeMetrics()) {
      var start = 0.0;
      while (start < metric.length) {
        final end = math.min(start + 6, metric.length);
        canvas.drawPath(metric.extractPath(start, end), paint);
        start = end + 4;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.radius != radius;
}
