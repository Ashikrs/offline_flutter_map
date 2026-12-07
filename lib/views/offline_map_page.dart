import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../models/state_map.dart';
import '../services/location_service.dart';
import '../services/offline_map_service.dart';
import '../utils/map_style_builder.dart';

class OfflineMapPage extends StatefulWidget {
  final StateMap state;

  const OfflineMapPage({super.key, required this.state});

  @override
  State<OfflineMapPage> createState() => _OfflineMapPageState();
}

class _OfflineMapPageState extends State<OfflineMapPage> {
  String? _style;
  String? _error;

  MapLibreMapController? _mapController;

  final LocationService _locationService = LocationService();

  bool _locationEnabled = false;
  bool _isLocating = false;

  @override
  void initState() {
    super.initState();

    _prepare();

    // Request permission after the UI is loaded.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _requestLocationPermission();
      }
    });
  }

  Future<void> _requestLocationPermission() async {
    final granted = await _locationService.requestLocationPermission();

    if (!mounted) return;

    setState(() {
      _locationEnabled = granted;
    });
  }

  Future<void> _prepare() async {
    try {
      final service = Get.find<OfflineMapService>();

      final file = await service.mapFile(widget.state.id);

      if (!await file.exists()) {
        throw StateError('Map archive was removed');
      }

      final glyphs = await service.glyphsUrl();

      final style = MapStyleBuilder.build(widget.state, file.path, glyphs);

      if (mounted) {
        setState(() => _style = style);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    }
  }

  // Move camera to the user's current location.
  Future<void> _moveToCurrentLocation() async {
    if (_isLocating || _mapController == null) return;

    setState(() => _isLocating = true);

    try {
      final position = await _locationService.getCurrentLocation();

      if (!mounted || position == null) return;

      setState(() => _locationEnabled = true);

      final bounds = widget.state.bounds;

      // Check if the current location is inside
      // the downloaded map's rectangular boundary.
      final isInside =
          position.latitude >= bounds[1] &&
          position.latitude <= bounds[3] &&
          position.longitude >= bounds[0] &&
          position.longitude <= bounds[2];

      if (!isInside) {
        Get.snackbar(
          'Outside downloaded area',
          'Your current location is outside '
              '${widget.state.name}',
        );
        return;
      }

      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(position.latitude, position.longitude),
          16,
        ),
      );
    } catch (e) {
      if (mounted) {
        Get.snackbar('Location Error', e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  Future<void> _addKeralaBoundary() async {
    final controller = _mapController;
    if (controller == null) return;

    try {
      final geoJsonString = await rootBundle.loadString(
        'assets/geojson/kerala_boundary.geojson',
      );

      final geoJson = jsonDecode(geoJsonString) as Map<String, dynamic>;

      await controller.addGeoJsonSource('kerala-boundary-source', geoJson);

      await controller.addLineLayer(
        'kerala-boundary-source',
        'kerala-boundary-line',
        const LineLayerProperties(
          lineColor: '#00C853',
          lineWidth: 3.0,
          lineOpacity: 1.0,
        ),
      );
    } catch (e) {
      debugPrint('Kerala boundary error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bounds = widget.state.bounds;

    return Scaffold(
      appBar: AppBar(title: Text('${widget.state.name} • Offline')),
      body: _error != null
          ? Center(child: Text(_error!))
          : _style == null
          ? const Center(child: CircularProgressIndicator())
          : MapLibreMap(
              styleString: _style!,

              onMapCreated: (controller) {
                _mapController = controller;
              },
              onStyleLoadedCallback: () async {
                await _addKeralaBoundary();
              },

              initialCameraPosition: CameraPosition(
                target: LatLng(widget.state.latitude, widget.state.longitude),
                zoom: 8,
              ),

              // Enable only after permission is granted.
              myLocationEnabled: _locationEnabled,

              myLocationTrackingMode: MyLocationTrackingMode.none,

              cameraTargetBounds: CameraTargetBounds(
                LatLngBounds(
                  southwest: LatLng(bounds[1], bounds[0]),
                  northeast: LatLng(bounds[3], bounds[2]),
                ),
              ),

              minMaxZoomPreference: const MinMaxZoomPreference(6, 19),

              compassEnabled: true,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
            ),

      floatingActionButton: _style == null || _error != null
          ? null
          : FloatingActionButton(
              onPressed: _isLocating ? null : _moveToCurrentLocation,
              backgroundColor: Colors.white,
              child: _isLocating
                  ? const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.my_location,
                      color: _locationEnabled ? Colors.blue : Colors.grey,
                    ),
            ),
    );
  }
}
