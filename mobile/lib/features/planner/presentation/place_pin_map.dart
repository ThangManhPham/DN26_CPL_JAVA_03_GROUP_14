import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/map/street_map_tiles.dart';
import '../../../core/theme/app_theme.dart';
import '../data/date_plan_repository.dart';

/// Bản đồ tương tác (kéo / phóng). Tile phố kiểu Google; ghim quán từ kết quả tìm.
class PlacePinMap extends StatefulWidget {
  const PlacePinMap({
    super.key,
    required this.places,
    required this.selectedIds,
    required this.onToggle,
    required this.centerLat,
    required this.centerLon,
    this.searchQuery,
    this.city,
    this.zoom = 14,
  });

  final List<MapPlace> places;
  final Set<String> selectedIds;
  final ValueChanged<MapPlace> onToggle;
  final double centerLat;
  final double centerLon;
  final String? searchQuery;
  final String? city;
  final double zoom;

  @override
  State<PlacePinMap> createState() => _PlacePinMapState();
}

class _PlacePinMapState extends State<PlacePinMap> {
  final MapController _controller = MapController();
  bool _ready = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(PlacePinMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_ready) return;
    final moved = oldWidget.centerLat != widget.centerLat ||
        oldWidget.centerLon != widget.centerLon ||
        oldWidget.places.length != widget.places.length ||
        oldWidget.selectedIds.length != widget.selectedIds.length;
    if (moved) _fit();
  }

  void _fit() {
    final selected = widget.places.where((place) => widget.selectedIds.contains(place.id)).toList();
    final focus = selected.isNotEmpty ? selected : widget.places;
    if (focus.isEmpty) {
      _controller.move(LatLng(widget.centerLat, widget.centerLon), widget.zoom);
      return;
    }
    if (focus.length == 1) {
      _controller.move(LatLng(focus.first.lat, focus.first.lon), 16);
      return;
    }
    _controller.fitCamera(
      CameraFit.coordinates(
        coordinates: [for (final place in focus) LatLng(place.lat, place.lon)],
        padding: const EdgeInsets.fromLTRB(36, 36, 36, 48),
        maxZoom: 16,
      ),
    );
  }

  Future<void> _openGoogleMaps() async {
    final selected = widget.places.where((place) => widget.selectedIds.contains(place.id));
    final uri = selected.isNotEmpty
        ? Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(
              '${selected.first.lat},${selected.first.lon}',
            )}',
          )
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(
              [
                if (widget.searchQuery != null && widget.searchQuery!.trim().isNotEmpty) widget.searchQuery!.trim(),
                if (widget.city != null && widget.city!.trim().isNotEmpty) widget.city!.trim(),
                if ((widget.searchQuery == null || widget.searchQuery!.trim().isEmpty) &&
                    (widget.city == null || widget.city!.trim().isEmpty))
                  '${widget.centerLat},${widget.centerLon}',
              ].join(' '),
            )}',
          );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 280,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: const [
                BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 2)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: FlutterMap(
                mapController: _controller,
                options: MapOptions(
                  initialCenter: LatLng(widget.centerLat, widget.centerLon),
                  initialZoom: widget.zoom,
                  minZoom: 11,
                  maxZoom: 19,
                  onMapReady: () {
                    _ready = true;
                    _fit();
                  },
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.pinchZoom |
                        InteractiveFlag.drag |
                        InteractiveFlag.doubleTapZoom |
                        InteractiveFlag.scrollWheelZoom,
                  ),
                ),
                children: [
                  const StreetMapTiles(),
                  MarkerLayer(
                    markers: [
                      for (final place in widget.places)
                        Marker(
                          point: LatLng(place.lat, place.lon),
                          width: 44,
                          height: 52,
                          alignment: Alignment.topCenter,
                          child: GestureDetector(
                            onTap: () => widget.onToggle(place),
                            child: GoogleStylePin(
                              selected: widget.selectedIds.contains(place.id),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('openGoogleMaps'),
            onPressed: _openGoogleMaps,
            icon: const Icon(Icons.map_outlined, size: 18),
            label: const Text('Mở trên Google Maps'),
          ),
        ),
      ],
    );
  }
}
