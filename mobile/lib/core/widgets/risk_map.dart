import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_tokens.dart';
import '../../features/map/domain/hotspot.dart';

/// A route drawn on the map: GeoJSON `[lng, lat]` pairs, newest plan's geometry.
class MapLine {
  const MapLine({
    required this.points,
    this.color = Tokens.primary,
    this.width = 5,
    this.dashed = false,
  });

  final List<List<double>> points;
  final Color color;
  final double width;
  final bool dashed;

  List<LatLng> get latLngs => [
        for (final point in points)
          if (point.length > 1) LatLng(point[1], point[0]),
      ];
}

/// A plain latitude/longitude point drawn as the "you are here" dot.
class MapPoint {
  const MapPoint(this.lat, this.lng);

  final double lat;
  final double lng;
}

/// The real street map (OpenStreetMap tiles, via `flutter_map`) with the live hotspot
/// cells on their actual coordinates and any planned route drawn on top.
///
/// The mockup's illustrated SVG is no longer used here: it was the same fixed picture on
/// every screen and every trip, and the markers were spread over a fixed rectangle rather
/// than placed geographically.
class RiskMap extends StatefulWidget {
  const RiskMap({
    super.key,
    required this.cells,
    this.onCellTap,
    this.markerLimit = 60,
    this.lines = const [],
    this.centerLat,
    this.centerLng,
    this.zoom = 13,
    this.interactive = true,
    this.fitKey,
    this.padding = const EdgeInsets.all(56),
    this.maxZoom = 15,
    this.attributionBottom = 6,
    this.userPoint,
  });

  final List<HotspotCell> cells;
  final ValueChanged<HotspotCell>? onCellTap;
  final int markerLimit;

  /// Route lines drawn above the tiles.
  final List<MapLine> lines;

  /// When both are set the camera starts there at [zoom]; otherwise it fits all
  /// markers and lines.
  final double? centerLat;
  final double? centerLng;
  final double zoom;
  final bool interactive;

  /// Changing this value re-fits the camera (e.g. when the shown route toggles).
  final Object? fitKey;
  final EdgeInsets padding;
  final double maxZoom;
  final double attributionBottom;

  /// Current position dot (the drive screen moves it along the route).
  final MapPoint? userPoint;

  @override
  State<RiskMap> createState() => _RiskMapState();
}

class _RiskMapState extends State<RiskMap> {
  /// Widget tests run without a tile server (and must stay offline); the map still draws
  /// its background, markers and route lines there.
  static final bool _tilesEnabled =
      !Platform.environment.containsKey('FLUTTER_TEST');

  final MapController _controller = MapController();
  bool _ready = false;

  List<HotspotCell> get _shownCells =>
      widget.cells.take(widget.markerLimit).toList();

  List<LatLng> _fitPoints() => [
        for (final cell in _shownCells) LatLng(cell.lat, cell.lng),
        if (widget.userPoint != null)
          LatLng(widget.userPoint!.lat, widget.userPoint!.lng),
        for (final line in widget.lines) ...line.latLngs,
      ];

  CameraFit? get _fit {
    if (widget.centerLat != null && widget.centerLng != null) return null;
    final points = _fitPoints();
    if (points.length < 2) return null;
    return CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(points),
      padding: widget.padding,
      maxZoom: widget.maxZoom,
    );
  }

  MapOptions _options() {
    final fit = _fit;
    final points = _fitPoints();
    final hasCenter = widget.centerLat != null && widget.centerLng != null;
    return MapOptions(
      initialCenter: hasCenter
          ? LatLng(widget.centerLat!, widget.centerLng!)
          : (points.isNotEmpty ? points.first : const LatLng(54.5, -3.0)),
      initialZoom:
          hasCenter ? widget.zoom : (points.isEmpty ? 5.2 : widget.zoom),
      initialCameraFit: fit,
      minZoom: 3,
      maxZoom: 19,
      backgroundColor: Tokens.mapBg,
      backgroundGridOptions: null,
      onMapReady: () => _ready = true,
      interactionOptions: InteractionOptions(
        flags: widget.interactive
            ? InteractiveFlag.all & ~InteractiveFlag.rotate
            : InteractiveFlag.none,
      ),
    );
  }

  void _refit() {
    final fit = _fit;
    if (fit == null || !_ready) return;
    final points = _fitPoints();
    if (points.length < 2) return;
    _controller.fitCamera(fit);
  }

  @override
  void didUpdateWidget(covariant RiskMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fitKey != widget.fitKey ||
        oldWidget.centerLat != widget.centerLat ||
        oldWidget.centerLng != widget.centerLng ||
        oldWidget.lines.length != widget.lines.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refit();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cells = _shownCells;
    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: _controller,
          options: _options(),
          children: [
            if (_tilesEnabled)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'app.saferoute.saferoute',
                maxZoom: 19,
              ),
            if (widget.lines.isNotEmpty)
              PolylineLayer(
                polylines: [
                  for (final line in widget.lines)
                    if (line.latLngs.length > 1)
                      Polyline(
                        points: line.latLngs,
                        strokeWidth: line.width,
                        color: line.color,
                        borderColor: Colors.white,
                        borderStrokeWidth: 2,
                        pattern: line.dashed
                            ? StrokePattern.dashed(segments: const [10, 8])
                            : const StrokePattern.solid(),
                      ),
                ],
              ),
            MarkerLayer(
              markers: [
                for (final cell in cells)
                  Marker(
                    point: LatLng(cell.lat, cell.lng),
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    child: _RiskMarker(cell: cell, onTap: widget.onCellTap),
                  ),
                if (widget.userPoint != null)
                  Marker(
                    point: LatLng(
                      widget.userPoint!.lat,
                      widget.userPoint!.lng,
                    ),
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    child: const _UserDot(),
                  ),
              ],
            ),
          ],
        ),
        if (_tilesEnabled)
          Positioned(
            right: 6,
            bottom: widget.attributionBottom,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: Tokens.surface.withAlpha(200),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '© OpenStreetMap',
                  style: TextStyle(fontSize: 9, color: Tokens.muted),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _UserDot extends StatelessWidget {
  const _UserDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: Tokens.primary.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: Tokens.primary,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
        ),
      ),
    );
  }
}

class _RiskMarker extends StatelessWidget {
  const _RiskMarker({required this.cell, this.onTap});

  final HotspotCell cell;
  final ValueChanged<HotspotCell>? onTap;

  @override
  Widget build(BuildContext context) {
    final danger = cell.riskBand == 'danger';
    final size = danger ? 32.0 : 28.0;
    return GestureDetector(
      onTap: onTap == null ? null : () => onTap!(cell),
      child: Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: danger ? Tokens.danger : Tokens.caution,
              width: 3,
            ),
            boxShadow: danger ? Tokens.shadowDanger : null,
          ),
          alignment: Alignment.center,
          child: Text(
            '!',
            style: TextStyle(
              fontFamily: Tokens.fontLatin,
              color: danger ? Tokens.dangerInk : Tokens.cautionInk,
              fontWeight: FontWeight.w800,
              fontSize: danger ? 15 : 13,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
