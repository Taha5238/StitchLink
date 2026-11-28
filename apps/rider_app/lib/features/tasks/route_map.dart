import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

/// The two stops and the rider on a plain grid. Street directions open in the phone's map app,
/// because no map provider has been chosen for the product (G11).
class RouteMap extends StatelessWidget {
  const RouteMap({super.key, required this.origin, required this.destination, this.rider});

  final JsonMap origin;
  final JsonMap destination;
  final (double, double)? rider;

  static (double, double)? _point(JsonMap stop) {
    final lat = double.tryParse('${stop['latitude']}'), lng = double.tryParse('${stop['longitude']}');
    return lat == null || lng == null ? null : (lat, lng);
  }

  @override
  Widget build(BuildContext context) {
    final from = _point(origin), to = _point(destination);
    return Semantics(
      label: 'Route sketch from ${origin['name']} to ${destination['name']}',
      child: Container(
        height: 240,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: SlColors.ivory, borderRadius: BorderRadius.circular(SlRadius.large)),
        child: from == null && to == null
            ? const Center(child: Text('No map position for this address.'))
            : CustomPaint(size: Size.infinite, painter: _Painter(from, to, rider)),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  const _Painter(this.from, this.to, this.rider);

  final (double, double)? from;
  final (double, double)? to;
  final (double, double)? rider;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = SlColors.border;
    for (var x = 0.0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final all = [?from, ?to, ?rider];
    if (all.isEmpty) return;
    final minLat = all.map((p) => p.$1).reduce(math.min), maxLat = all.map((p) => p.$1).reduce(math.max);
    final minLng = all.map((p) => p.$2).reduce(math.min), maxLng = all.map((p) => p.$2).reduce(math.max);
    // A minimum span keeps a single point in the middle.
    final latSpan = math.max(maxLat - minLat, 0.004), lngSpan = math.max(maxLng - minLng, 0.004);
    Offset place((double, double) p) => Offset(
      size.width / 2 + (p.$2 - (minLng + maxLng) / 2) / lngSpan * (size.width - 56),
      size.height / 2 - (p.$1 - (minLat + maxLat) / 2) / latSpan * (size.height - 56),
    );
    final line = Paint()
      ..color = SlColors.primary
      ..strokeWidth = 3;
    if (from != null && to != null) canvas.drawLine(place(from!), place(to!), line);
    void pin((double, double)? p, Color color, double radius) {
      if (p == null) return;
      canvas.drawCircle(place(p), radius + 3, Paint()..color = SlColors.surface);
      canvas.drawCircle(place(p), radius, Paint()..color = color);
    }

    pin(from, SlColors.muted, 8);
    pin(to, SlColors.primaryDark, 8);
    pin(rider, SlColors.success, 10);
  }

  @override
  bool shouldRepaint(_Painter old) => old.from != from || old.to != to || old.rider != rider;
}
