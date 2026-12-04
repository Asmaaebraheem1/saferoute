import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../features/map/domain/hotspot.dart';
import '../theme/app_theme.dart';
import '../utils/risk.dart';

/// Lightweight canvas map: no tile provider, no API key, works offline.
/// Cells are drawn as rounded rectangles projected from lat/lng.
class HotspotMap extends StatelessWidget {
  const HotspotMap({
    super.key,
    required this.cells,
    this.route,
    this.origin,
    this.destination,
    this.selectedCellId,
    this.onCellTap,
    this.height = 260,
    this.dim = false,
  });

  final List<HotspotCell> cells;
  final List<List<double>>? route;
  final List<double>? origin;
  final List<double>? destination;
  final String? selectedCellId;
  final void Function(HotspotCell cell)? onCellTap;
  final double height;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final points = <List<double>>[
      ...cells.map((cell) => [cell.lat, cell.lng]),
      if (route != null) ...route!.map((point) => [point[1], point[0]]),
      if (origin != null) origin!,
      if (destination != null) destination!,
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: height,
        color: const Color(0xFFE8EEF6),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final projection = _Projection(
              points: points,
              size: Size(constraints.maxWidth, constraints.maxHeight),
            );
            return Stack(
              children: [
                CustomPaint(
                  size: Size(constraints.maxWidth, constraints.maxHeight),
                  painter: _MapPainter(
                    cells: cells,
                    projection: projection,
                    route: route,
                    origin: origin,
                    destination: destination,
                    selectedCellId: selectedCellId,
                    dim: dim,
                  ),
                ),
                if (onCellTap != null)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) {
                        final tapped = _nearestCell(
                          details.localPosition,
                          cells,
                          projection,
                        );
                        if (tapped != null) onCellTap!(tapped);
                      },
                    ),
                  ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(230),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      children: [
                        _LegendDot(color: AppTheme.safe, label: ''),
                        SizedBox(width: 4),
                        _LegendDot(color: AppTheme.caution, label: ''),
                        SizedBox(width: 4),
                        _LegendDot(color: AppTheme.danger, label: ''),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  HotspotCell? _nearestCell(
    Offset position,
    List<HotspotCell> cells,
    _Projection projection,
  ) {
    HotspotCell? best;
    var bestDistance = double.infinity;
    for (final cell in cells) {
      final offset = projection.project(cell.lat, cell.lng);
      final distance = (offset - position).distance;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = cell;
      }
    }
    return bestDistance < 48 ? best : null;
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        if (label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(label, style: const TextStyle(fontSize: 10)),
          ),
      ],
    );
  }
}

class _Projection {
  _Projection({required List<List<double>> points, required this.size}) {
    if (points.isEmpty) {
      minLat = 51.4;
      maxLat = 51.6;
      minLng = -0.3;
      maxLng = 0.05;
      return;
    }
    minLat = points.map((p) => p[0]).reduce(math.min);
    maxLat = points.map((p) => p[0]).reduce(math.max);
    minLng = points.map((p) => p[1]).reduce(math.min);
    maxLng = points.map((p) => p[1]).reduce(math.max);
    final latSpan = (maxLat - minLat).abs();
    final lngSpan = (maxLng - minLng).abs();
    if (latSpan < 0.01) {
      minLat -= 0.005;
      maxLat += 0.005;
    }
    if (lngSpan < 0.01) {
      minLng -= 0.005;
      maxLng += 0.005;
    }
    const padding = 24.0;
    _inner = Rect.fromLTRB(
      padding,
      padding,
      size.width - padding,
      size.height - padding,
    );
  }

  final Size size;
  late final Rect _inner;
  late double minLat;
  late double maxLat;
  late double minLng;
  late double maxLng;

  Offset project(double lat, double lng) {
    final x = (lng - minLng) / (maxLng - minLng);
    final y = 1 - (lat - minLat) / (maxLat - minLat);
    return Offset(
      _inner.left + x * _inner.width,
      _inner.top + y * _inner.height,
    );
  }

  double get cellWidth => math.max(6, _inner.width / 38);
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.cells,
    required this.projection,
    this.route,
    this.origin,
    this.destination,
    this.selectedCellId,
    this.dim = false,
  });

  final List<HotspotCell> cells;
  final _Projection projection;
  final List<List<double>>? route;
  final List<double>? origin;
  final List<double>? destination;
  final String? selectedCellId;
  final bool dim;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xFFD7E1ED)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (var i = 1; i < 6; i++) {
      final dx = size.width / 6 * i;
      final dy = size.height / 6 * i;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), grid);
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), grid);
    }

    for (final cell in cells) {
      final center = projection.project(cell.lat, cell.lng);
      final radius = projection.cellWidth / 2 + 3;
      final paint = Paint()
        ..color = riskColor(cell.riskBand).withAlpha(dim ? 60 : 150)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: radius * 2,
            height: radius * 2,
          ),
          const Radius.circular(4),
        ),
        paint,
      );
      if (cell.cellId == selectedCellId) {
        canvas.drawCircle(
          center,
          radius + 4,
          Paint()
            ..color = AppTheme.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    if (route != null && route!.length > 1) {
      final path = Path();
      for (var i = 0; i < route!.length; i++) {
        final point = projection.project(route![i][1], route![i][0]);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = AppTheme.brand.withAlpha(60)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = AppTheme.brand
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }

    if (origin != null) {
      _pin(
        canvas,
        projection.project(origin![0], origin![1]),
        AppTheme.brand,
        'A',
      );
    }
    if (destination != null) {
      _pin(
        canvas,
        projection.project(destination![0], destination![1]),
        AppTheme.danger,
        'B',
      );
    }
  }

  void _pin(Canvas canvas, Offset center, Color color, String label) {
    canvas.drawCircle(center, 12, Paint()..color = Colors.white);
    canvas.drawCircle(center, 10, Paint()..color = color);
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _MapPainter oldDelegate) {
    return oldDelegate.cells != cells ||
        oldDelegate.selectedCellId != selectedCellId ||
        oldDelegate.route != route;
  }
}
