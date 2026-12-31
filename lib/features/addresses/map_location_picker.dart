import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class MapLocationPicker extends StatefulWidget {
  const MapLocationPicker({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  });

  final double? initialLatitude;
  final double? initialLongitude;

  static Future<LatLng?> pick(
    BuildContext context, {
    double? latitude,
    double? longitude,
  }) {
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
  bool _hasPin = false;
  String? _error;

  void _select(LatLng point) {
    setState(() {
      _hasPin = true;
      _point = point;
      _error = null;
    });
  }

  @override
  void initState() {
    super.initState();
    _hasPin = widget.initialLatitude != null && widget.initialLongitude != null;
    _point = _hasPin
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : _fallback;
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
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
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Telefonun konum servisi kapalı.');
      }
      var permission = await Geolocator.checkPermission();
      if (!mounted) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError(
          'Konum izni verilmedi. Haritayı kaydırarak elle seçebilirsin.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      _select(point);
      _mapController.move(point, 18);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is StateError
              ? error.message
              : 'Konum alınamadı. Haritaya dokunarak seçim yapabilirsin.';
        });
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
      backgroundColor: const Color(0xFFFFF8F5),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: SizedBox(
        width: 620,
        height: height * .9,
        child: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF64263F), Color(0xFFB62651)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.location_searching_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Teslimat noktanı seç',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Haritaya dokunarak bina girişini işaretle.',
                            style: TextStyle(
                              color: Color(0xFFEEE7F2),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Kapat',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 16,
                ),
                child: Column(
                  children: [
                    TextButton.icon(
                      onPressed: _locating ? null : _useCurrentLocation,
                      icon: _locating
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 20),
                      label: Text(
                        _locating ? 'Konum aranıyor…' : 'Konumumu kullan',
                      ),
                    ),
                    if (_error != null)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: (height * .9 - 286).clamp(250.0, 480.0),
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
                            initialZoom: widget.initialLatitude == null
                                ? 6
                                : 16,
                            minZoom: 3,
                            maxZoom: 19,
                            onTap: (_, point) {
                              _select(point);
                              _mapController.move(
                                point,
                                _mapController.camera.zoom,
                              );
                            },
                            onPositionChanged: (camera, hasGesture) {
                              if (hasGesture && mounted) {
                                _select(camera.center);
                              }
                            },
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.gazinizx.wafflecim',
                              maxNativeZoom: 19,
                            ),
                            ExpandableAttributionLayer(
                              alignment: Alignment.topLeft,
                              customButtonTooltipTextBuilder: (open) =>
                                  open ? 'Kaynağı gizle' : 'Harita kaynağı',
                              expandedBuilder: (_) => const Text(
                                '© OpenStreetMap contributors',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        const IgnorePointer(
                          child: Center(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: 34),
                              child: Icon(
                                Icons.location_pin,
                                color: Color(0xFFB62651),
                                size: 52,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 12,
                          child: Column(
                            children: [
                              _MapControl(
                                icon: Icons.add_rounded,
                                onTap: () => _zoom(1),
                              ),
                              const SizedBox(height: 7),
                              _MapControl(
                                icon: Icons.remove_rounded,
                                onTap: () => _zoom(-1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 16, 14),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFCF1F6),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.gps_fixed_rounded,
                            color: Color(0xFFB62651),
                            size: 17,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _hasPin
                                  ? '${_point.latitude.toStringAsFixed(6)}, ${_point.longitude.toStringAsFixed(6)}'
                                  : 'Henüz konum seçmedin.',
                              style: const TextStyle(
                                color: Color(0xFF64263F),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _locating || !_hasPin
                            ? null
                            : () => Navigator.pop(context, _point),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Konumu seç'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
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
    child: Tooltip(
      message: icon == Icons.add_rounded ? 'Yakınlaştır' : 'Uzaklaştır',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: const Color(0xFF64263F), size: 22),
        ),
      ),
    ),
  );
}
