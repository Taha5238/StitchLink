import 'dart:math';

import 'package:flutter/material.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

enum MarkerKind { rider, origin, destination }

class MapMarker {
  const MapMarker(this.kind, this.latitude, this.longitude, this.label);

  final MarkerKind kind;
  final double latitude;
  final double longitude;
  final String label;

  static MapMarker? from(MarkerKind kind, Object? lat, Object? lng, String label) {
    final y = double.tryParse('$lat'), x = double.tryParse('$lng');
    return y == null || x == null ? null : MapMarker(kind, y, x, label);
  }
}

/// Plots positions relative to each other. It has no street tiles: a maps provider is not configured.
class LiveMap extends StatelessWidget {
  const LiveMap({super.key, required this.markers, this.path = const [], this.height = 340});

  final List<MapMarker> markers;

  /// [latitude, longitude] breadcrumb trail.
  final List<List<double>> path;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (markers.isEmpty) {
      return SizedBox(
        height: height,
        child: const SlMessageState(title: 'No live positions', icon: Icons.location_off_outlined),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(color: SlColors.ivory, borderRadius: BorderRadius.circular(SlRadius.medium)),
          child: Semantics(
            label: 'Position plot: ${markers.map((m) => m.label).join(', ')}',
            child: CustomPaint(painter: _MapPainter(markers, path)),
          ),
        ),
        const SizedBox(height: SlSpace.xs),
        Text(
          'Relative position plot (no map tiles). Maroon: rider · Green: destination · Amber: origin.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.markers, this.path);

  final List<MapMarker> markers;
  final List<List<double>> path;

  @override
  void paint(Canvas canvas, Size size) {
    final lats = [...markers.map((m) => m.latitude), ...path.map((p) => p[0])];
    final lngs = [...markers.map((m) => m.longitude), ...path.map((p) => p[1])];
    final minLat = lats.reduce(min), minLng = lngs.reduce(min);
    final span = max(max(lats.reduce(max) - minLat, lngs.reduce(max) - minLng), 0.005);
    const pad = 40.0;
    final side = max(min(size.width, size.height) - pad * 2, 1.0);
    final dx = (size.width - side) / 2, dy = (size.height - side) / 2;
    Offset at(double lat, double lng) =>
        Offset(dx + (lng - minLng) / span * side, dy + side - (lat - minLat) / span * side);

    final grid = Paint()
      ..color = SlColors.surface
      ..strokeWidth = 6;
    for (var x = 0.0; x < size.width; x += 70) {
      canvas.drawLine(Offset(x, 0), Offset(x + 30, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 60) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - 20), grid);
    }
    if (path.length > 1) {
      final trail = Path()..moveTo(at(path[0][0], path[0][1]).dx, at(path[0][0], path[0][1]).dy);
      for (final point in path.skip(1)) {
        final offset = at(point[0], point[1]);
        trail.lineTo(offset.dx, offset.dy);
      }
      canvas.drawPath(
        trail,
        Paint()
          ..color = SlColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    for (final marker in markers) {
      final point = at(marker.latitude, marker.longitude);
      final color = switch (marker.kind) {
        MarkerKind.rider => SlColors.primary,
        MarkerKind.origin => SlColors.warning,
        MarkerKind.destination => SlColors.success,
      };
      canvas.drawCircle(point, 11, Paint()..color = SlColors.surface);
      canvas.drawCircle(point, 8, Paint()..color = color);
      final text = TextPainter(
        text: TextSpan(
          text: marker.label,
          style: const TextStyle(color: SlColors.textPrimary, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 130);
      text.paint(canvas, point + Offset(-text.width / 2, 12));
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.markers != markers || old.path != path;
}
