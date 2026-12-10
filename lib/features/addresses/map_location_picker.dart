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

  void _zoom(double amount) {
    try {
      final camera = _mapController.camera;
      _mapController.move(
        camera.center,
        (camera.zoom + amount).clamp(3.0, 19.0).toDouble(),
      );
    } catch (_) {
      // The map controller is not attached until the map has rendered.
    }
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
        throw Exception('Konum izni verilmedi. Haritayı kaydırarak elle seçebilirsin.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.best),
      );
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _point = point);
      _mapController.move(point, 18);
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
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      backgroundColor: const Color(0xFFFFF8F0),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: SizedBox(
        width: 620,
        height: height * .84,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF3A2947), Color(0xFFD94C68)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.location_searching_rounded, color: Colors.white, size: 23),
                ),
                const SizedBox(width: 11),
                const Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Teslimat noktanı seç', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                    SizedBox(height: 3),
                    Text('Haritayı kaydır, pini tam kapının önüne getir.', style: TextStyle(color: Color(0xFFF7E7ED), fontSize: 10)),
                  ],
                )),
                IconButton(
                  tooltip: 'Kapat',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 12, 15, 10),
              child: Row(children: [
                const Icon(Icons.touch_app_rounded, color: Color(0xFFD94C68), size: 18),
                const SizedBox(width: 7),
                const Expanded(child: Text(
                  'Haritayı sürükleyerek veya yakınlaştırarak teslimat yerini hassaslaştır.',
                  style: TextStyle(color: Color(0xFF51485A), fontSize: 10, height: 1.35),
                )),
                TextButton.icon(
                  onPressed: _locating ? null : _useCurrentLocation,
                  icon: _locating
                      ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location_rounded, size: 16),
                  label: const Text('Konumum'),
                ),
              ]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _point,
                          initialZoom: 16,
                          minZoom: 3,
                          maxZoom: 19,
                          onTap: (_, point) {
                            setState(() => _point = point);
                            _mapController.move(point, _mapController.camera.zoom);
                          },
                          onPositionChanged: (camera, hasGesture) {
                            if (hasGesture && mounted) {
                              setState(() => _point = camera.center);
                            }
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.gazinizx.wafflecim',
                            maxNativeZoom: 19,
                          ),
                          const RichAttributionWidget(
                            attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
                          ),
                        ],
                      ),
                      const IgnorePointer(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 34),
                            child: Icon(Icons.location_pin, color: Color(0xFFD94C68), size: 52),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        bottom: 12,
                        child: Column(children: [
                          _MapControl(icon: Icons.add_rounded, onTap: () => _zoom(1)),
                          const SizedBox(height: 7),
                          _MapControl(icon: Icons.remove_rounded, onTap: () => _zoom(-1)),
                        ]),
                      ),
                      Positioned(
                        left: 10,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .94),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.place_rounded, color: Color(0xFFD94C68), size: 14),
                            SizedBox(width: 5),
                            Text('Teslimat noktası', style: TextStyle(color: Color(0xFF3A2947), fontSize: 10, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 11, 16, 14),
              child: Column(children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEDE2),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(children: [
                    const Icon(Icons.gps_fixed_rounded, color: Color(0xFFD94C68), size: 17),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      '${_point.latitude.toStringAsFixed(6)}, ${_point.longitude.toStringAsFixed(6)}',
                      style: const TextStyle(color: Color(0xFF3A2947), fontSize: 11, fontWeight: FontWeight.w800),
                    )),
                    const Text('Seçilen koordinat', style: TextStyle(color: Color(0xFF766F7E), fontSize: 9)),
                  ]),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Vazgeç'),
                  )),
                  const SizedBox(width: 9),
                  Expanded(flex: 2, child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, _point),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Bu konumu kaydet'),
                  )),
                ]),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapControl extends StatelessWidget {
  const _MapControl({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    elevation: 3,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(icon, color: const Color(0xFF3A2947), size: 22),
      ),
    ),
  );
}
