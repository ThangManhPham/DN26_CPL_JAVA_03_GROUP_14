import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/map/street_map_tiles.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../data/date_plan_repository.dart';
import '../data/memory_places.dart';

class CoupleMapScreen extends StatefulWidget {
  const CoupleMapScreen({super.key, required this.plans});

  final ApiDatePlanRepository plans;

  @override
  State<CoupleMapScreen> createState() => _CoupleMapScreenState();
}

class _CoupleMapScreenState extends State<CoupleMapScreen> {
  final MapController _map = MapController();
  List<MemoryPlace> _places = const [];
  String? _error;
  bool _loading = true;
  bool _ready = false;
  bool _satellite = false;
  String? _selectedId;

  MemoryPlace? get _selected {
    for (final place in _places) {
      if (place.id == _selectedId) return place;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final plans = await widget.plans.list();
      final places = memoryPlacesFrom(plans);
      if (!mounted) return;
      setState(() {
        _places = places;
        if (_selectedId != null && places.every((place) => place.id != _selectedId)) {
          _selectedId = null;
        }
      });
      if (_ready) _fit();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.userMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fit() {
    if (_places.isEmpty) {
      _map.move(const LatLng(16.0471, 108.2068), 5.4);
      return;
    }
    if (_places.length == 1) {
      _map.move(LatLng(_places.first.lat, _places.first.lon), 15);
      return;
    }
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: [for (final place in _places) LatLng(place.lat, place.lon)],
        padding: const EdgeInsets.fromLTRB(48, 96, 48, 180),
        maxZoom: 14,
      ),
    );
  }

  void _focus(MemoryPlace place) {
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: [LatLng(place.lat, place.lon)],
        padding: const EdgeInsets.fromLTRB(48, 140, 48, 240),
        minZoom: 15,
        maxZoom: 16.5,
      ),
    );
  }

  void _zoomBy(double delta) {
    if (!_ready) return;
    final camera = _map.camera;
    _map.move(camera.center, (camera.zoom + delta).clamp(4, 19));
  }

  Future<void> _openGoogleMaps(MemoryPlace place) async {
    final query = place.address?.trim().isNotEmpty == true
        ? place.address!
        : '${place.lat},${place.lon}';
    await launchUrl(
      Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: const LatLng(16.0471, 108.2068),
              initialZoom: 5.4,
              minZoom: 4,
              maxZoom: 19,
              onMapReady: () {
                _ready = true;
                _fit();
              },
              onTap: (tapPosition, point) => setState(() => _selectedId = null),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.pinchZoom |
                    InteractiveFlag.drag |
                    InteractiveFlag.doubleTapZoom |
                    InteractiveFlag.scrollWheelZoom,
              ),
            ),
            children: [
              StreetMapTiles(satellite: _satellite),
              if (_satellite) const StreetMapLabels(),
              MarkerLayer(
                markers: [
                  for (final place in _places)
                    Marker(
                      point: LatLng(place.lat, place.lon),
                      width: 44,
                      height: 52,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        key: Key('memoryPin_${place.id}'),
                        onTap: () {
                          setState(() => _selectedId = place.id);
                          _focus(place);
                        },
                        child: GoogleStylePin(selected: place.id == _selectedId),
                      ),
                    ),
                ],
              ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 2,
                    child: IconButton(
                      key: const Key('coupleMapBack'),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Material(
                      color: Colors.white,
                      elevation: 2,
                      borderRadius: BorderRadius.circular(28),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Text(
                          _places.isEmpty
                              ? 'Bản đồ kỷ niệm'
                              : '${_places.length} địa điểm của hai bạn',
                          key: const Key('coupleMapTitle'),
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: selected == null ? 16 : 200,
            child: Text(
              'Esri',
              style: TextStyle(
                fontSize: 11,
                color: _satellite ? Colors.white70 : const Color(0xFF5F6368),
                shadows: const [Shadow(color: Color(0x66000000), blurRadius: 4)],
              ),
            ),
          ),
          Positioned(
            right: 14,
            bottom: selected == null ? 28 : 210,
            child: Column(
              children: [
                _MapFab(
                  key: const Key('coupleMapLayers'),
                  icon: _satellite ? Icons.map_outlined : Icons.satellite_alt_outlined,
                  onTap: () => setState(() => _satellite = !_satellite),
                ),
                const SizedBox(height: 10),
                _MapFab(
                  key: const Key('coupleMapZoomIn'),
                  icon: Icons.add,
                  onTap: () => _zoomBy(1),
                ),
                const SizedBox(height: 10),
                _MapFab(
                  key: const Key('coupleMapZoomOut'),
                  icon: Icons.remove,
                  onTap: () => _zoomBy(-1),
                ),
                const SizedBox(height: 10),
                _MapFab(
                  key: const Key('coupleMapFit'),
                  icon: Icons.zoom_out_map,
                  onTap: _fit,
                ),
              ],
            ),
          ),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            _MapMessage(text: _error!, onRetry: _load)
          else if (_places.isEmpty)
            const _MapMessage(
              key: Key('coupleMapEmpty'),
              text: 'Chưa có quán gắn toạ độ. Trong Kế hoạch hẹn, tìm quán rồi gắn vào to-do — chỗ đó sẽ hiện trên bản đồ này.',
            ),
          if (selected != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: _PlaceCard(
                place: selected,
                onClose: () => setState(() => _selectedId = null),
                onDirections: () => _openGoogleMaps(selected),
              ),
            ),
        ],
      ),
    );
  }
}

class _MapFab extends StatelessWidget {
  const _MapFab({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 3,
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Icon(icon, color: AppColors.ink),
      ),
    ),
  );
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.place,
    required this.onClose,
    required this.onDirections,
  });

  final MemoryPlace place;
  final VoidCallback onClose;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final visit = place.visits.first;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Material(
          color: Colors.white,
          elevation: 8,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.place, color: Color(0xFFEA4335)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        place.name,
                        key: const Key('coupleMapPlaceName'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(onPressed: onClose, icon: const Icon(Icons.close)),
                  ],
                ),
                if (place.address != null && place.address!.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 40, bottom: 8),
                    child: Text(place.address!, style: const TextStyle(color: Color(0xFF6F676C), height: 1.35)),
                  ),
                Text(
                  [
                    visit.planTitle,
                    if (visit.date.isNotEmpty) visit.date,
                    if (place.visits.length > 1) '${place.visits.length} lần ghé',
                  ].join(' · '),
                  style: const TextStyle(fontSize: 13, color: Color(0xFF6F676C)),
                ),
                if (visit.task.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(visit.task, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('coupleMapDirections'),
                  onPressed: onDirections,
                  icon: const Icon(Icons.directions),
                  label: const Text('Chỉ đường trên Google Maps'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapMessage extends StatelessWidget {
  const _MapMessage({super.key, required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center, style: const TextStyle(height: 1.4)),
              if (onRetry != null) ...[
                const SizedBox(height: 12),
                TextButton(onPressed: onRetry, child: const Text('Thử lại')),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
