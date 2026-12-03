import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'theme.dart';

/// OpenStreetMap with the route drawn on top. Follows the runner when [follow] is on.
class RouteMap extends StatefulWidget {
  const RouteMap({super.key, required this.route, this.follow = false, this.interactive = true});

  final List<(double, double)> route;
  final bool follow;
  final bool interactive;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  final _ctrl = MapController();
  bool _ready = false;

  List<LatLng> get _pts => [for (final p in widget.route) LatLng(p.$1, p.$2)];

  @override
  void didUpdateWidget(RouteMap old) {
    super.didUpdateWidget(old);
    if (widget.follow && _ready && widget.route.isNotEmpty) {
      final last = widget.route.last;
      try {
        _ctrl.move(LatLng(last.$1, last.$2), _ctrl.camera.zoom);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final pts = _pts;
    final fit = !widget.follow && pts.length >= 2
        ? CameraFit.coordinates(coordinates: pts, padding: const EdgeInsets.all(36), maxZoom: 17)
        : null;
    return FlutterMap(
      mapController: _ctrl,
      options: MapOptions(
        initialCenter: pts.isNotEmpty ? pts.last : const LatLng(31.5204, 74.3587),
        initialZoom: pts.isNotEmpty ? 16.5 : 4,
        initialCameraFit: fit,
        backgroundColor: c.surface2,
        onMapReady: () => _ready = true,
        interactionOptions: InteractionOptions(
          flags: widget.interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.uhkstudios.fitfeet',
          tileBuilder: c.isDark ? darkModeTileBuilder : null,
        ),
        if (pts.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(points: pts, strokeWidth: 11, color: c.volt.withValues(alpha: 0.35)),
              Polyline(points: pts, strokeWidth: 5, color: c.isDark ? c.volt : const Color(0xFF0B0B0F)),
            ],
          ),
        if (pts.isNotEmpty)
          MarkerLayer(
            markers: [
              if (pts.length >= 2)
                Marker(
                  point: pts.first,
                  width: 16,
                  height: 16,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF0B0B0F), width: 3),
                    ),
                  ),
                ),
              Marker(
                point: pts.last,
                width: 22,
                height: 22,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.blaze,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [BoxShadow(color: c.blaze.withValues(alpha: 0.6), blurRadius: 12)],
                  ),
                ),
              ),
            ],
          ),
        const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
      ],
    );
  }
}
