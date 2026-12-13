import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// Nền phố sáng, gần kiểu Google Maps, không cần API key.
/// Vệ tinh dùng Esri World Imagery + lớp tên chỗ.
class StreetMapTiles extends StatelessWidget {
  const StreetMapTiles({super.key, this.satellite = false});

  final bool satellite;

  @override
  Widget build(BuildContext context) {
    if (satellite) {
      return TileLayer(
        urlTemplate:
            'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
        userAgentPackageName: 'com.ourspace.mobile',
        maxNativeZoom: 19,
        maxZoom: 19,
      );
    }
    return TileLayer(
      urlTemplate:
          'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
      userAgentPackageName: 'com.ourspace.mobile',
      maxNativeZoom: 19,
      maxZoom: 19,
    );
  }
}

class StreetMapLabels extends StatelessWidget {
  const StreetMapLabels({super.key});

  @override
  Widget build(BuildContext context) => TileLayer(
    urlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
    userAgentPackageName: 'com.ourspace.mobile',
    maxNativeZoom: 19,
    maxZoom: 19,
  );
}

class GoogleStylePin extends StatelessWidget {
  const GoogleStylePin({
    super.key,
    required this.selected,
    this.size = 40,
  });

  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = selected ? const Color(0xFFEA4335) : const Color(0xFF1A73E8);
    return Icon(
      Icons.location_on,
      size: size,
      color: color,
      shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 2))],
    );
  }
}
