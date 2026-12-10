import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class MapLocationPicker extends StatefulWidget {
  const MapLocationPicker({super.key, this.initialLatitude, this.initialLongitude});

  final double? initialLatitude;
  final double? initialLongitude;

  static Future<LatLng?> pick(BuildContext context, {double? latitude, double? longitude}) {
    return showDialog<LatLng>(
      context: context,
      builder: (_) => MapLocationPicker(
        initialLatitude: latitude,
        initialLongitude: longitude,
      ),
    );
  }

  @override
  State<MapLocationPicker> createState() => _MapLocationPickerState();
}

class _MapLocationPickerState extends State<MapLocationPicker> {
  static const _fallback = LatLng(39.0, 35.0);
  final MapController _mapController = MapController();
  late LatLng _point;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _point = widget.initialLatitude != null && widget.initialLongitude != null
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : _fallback;
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Telefonun konum servisi kapalı.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Konum izni verilmedi. Haritadan elle işaretleyebilirsin.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      setState(() => _point = LatLng(position.latitude, position.longitude));
      _mapController.move(_point, 17);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Teslimat konumunu seç'),
    content: SizedBox(
      width: 560,
      height: 430,
      child: Column(
        children: [
          const Text('Haritaya dokunarak teslimat noktasını tam konumunda işaretle.'),
          const SizedBox(height: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _point,
                  initialZoom: 15,
                  onTap: (_, point) => setState(() => _point = point),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.gazinizx.wafflecim',
                  ),
                  MarkerLayer(markers: [
                    Marker(
                      point: _point,
                      width: 48,
                      height: 56,
                      child: const Icon(Icons.location_pin, color: Color(0xFF7B3F63), size: 48),
                    ),
                  ]),
                  const RichAttributionWidget(
                    attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.my_location, color: Color(0xFF7B3F63), size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(
              '${_point.latitude.toStringAsFixed(6)}, ${_point.longitude.toStringAsFixed(6)}',
              style: const TextStyle(fontSize: 12),
            )),
            TextButton.icon(
              onPressed: _locating ? null : _useCurrentLocation,
              icon: _locating
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.gps_fixed),
              label: const Text('Konumum'),
            ),
          ]),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
      FilledButton.icon(
        onPressed: () => Navigator.pop(context, _point),
        icon: const Icon(Icons.check),
        label: const Text('Bu konumu kaydet'),
      ),
    ],
  );
}
