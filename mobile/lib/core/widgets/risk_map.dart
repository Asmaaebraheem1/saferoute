import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_tokens.dart';
import '../../features/map/domain/hotspot.dart';

/// The illustrated city map from the mockups, drawn to the exact SVG geometry,
/// with real hotspot cells projected on top of it.
class RiskMap extends StatelessWidget {
  const RiskMap({
    super.key,
    required this.cells,
    this.onCellTap,
    this.showUser = true,
    this.markerLimit = 6,
    this.art = 'assets/map/main.svg',
  });

  final List<HotspotCell> cells;
  final ValueChanged<HotspotCell>? onCellTap;
  final bool showUser;
  final int markerLimit;

  /// Bundled mockup vector art: `assets/map/main.svg` (also `route`, `place`, `drive`), each the
  /// exact SVG the design draws behind its cards.
  final String art;

  @override
  Widget build(BuildContext context) {
    final markers = _project(cells.take(markerLimit).toList());
    return Stack(
      fit: StackFit.expand,
      children: [
        SvgPicture.asset(art, fit: BoxFit.fill),
        if (showUser)
          const Positioned(
            left: 190 - 11,
            top: 440 - 11,
            child: _UserDot(),
          ),
        for (final marker in markers)
          Positioned(
            left: marker.position.dx,
            top: marker.position.dy,
            child: _RiskMarker(cell: marker.cell, onTap: onCellTap),
          ),
      ],
    );
  }

  /// Spread the real cells across the map area (design coords 20..368 × 130..600).
  List<_Marker> _project(List<HotspotCell> items) {
    if (items.isEmpty) return const [];
    final lats = items.map((c) => c.lat).toList();
    final lngs = items.map((c) => c.lng).toList();
    var minLat = lats.reduce(math.min);
    var maxLat = lats.reduce(math.max);
    var minLng = lngs.reduce(math.min);
    var maxLng = lngs.reduce(math.max);
    if ((maxLat - minLat).abs() < 0.0001) {
      minLat -= 0.002;
      maxLat += 0.002;
    }
    if ((maxLng - minLng).abs() < 0.0001) {
      minLng -= 0.002;
      maxLng += 0.002;
    }
    const left = 26.0, top = 130.0, width = 330.0, height = 430.0;
    return [
      for (final cell in items)
        _Marker(
          cell,
          Offset(
            left + (cell.lng - minLng) / (maxLng - minLng) * width - 14,
            top + (maxLat - cell.lat) / (maxLat - minLat) * height - 14,
          ),
        ),
    ];
  }
}

class _Marker {
  const _Marker(this.cell, this.position);

  final HotspotCell cell;
  final Offset position;
}

class _UserDot extends StatelessWidget {
  const _UserDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: Tokens.primary.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: Tokens.primary,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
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
    );
  }
}
