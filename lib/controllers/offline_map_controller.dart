import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:offline_state_maps/services/location_service.dart';

import '../models/state_map.dart';
import '../services/offline_map_service.dart';
import '../views/offline_map_page.dart';

class OfflineMapController extends GetxController {
  final OfflineMapService service;

  OfflineMapController(this.service);

  final states = <StateMap>[].obs;
  final installed = <StateMap>[].obs;

  final loading = true.obs;
  final downloadingId = ''.obs;
  final progress = 0.0.obs;
  final status = ''.obs;

  final isServerAvailable = false.obs;

  CancelToken? _cancelToken;

  @override
  void onInit() {
    super.onInit();
    initialize();
  }

  Future<void> initialize() async {
    if (downloadingId.value.isNotEmpty) return;

    loading.value = true;
    status.value = '';

    try {
      // Always load local maps first.
      final localMaps = await service.loadInstalled();

      installed.assignAll(localMaps);
      states.assignAll(localMaps);

      // Do not block access to installed maps while
      // waiting for the Render server.
      if (states.isNotEmpty) {
        loading.value = false;
      }

      // Fetch available maps from Render.
      final remote = await service.fetchAvailable();

      isServerAvailable.value = true;

      // Merge installed and remotely available maps.
      final merged = <String, StateMap>{
        for (final map in installed) map.id: map,
      };

      for (final map in remote) {
        merged[map.id] = map;
      }

      states.assignAll(merged.values);

      states.sort((a, b) => a.name.compareTo(b.name));

      if (states.isEmpty) {
        status.value = 'No offline maps available';
      }

      debugPrint('Available maps: ${remote.length}');

      debugPrint('Installed maps: ${installed.length}');
    } catch (e) {
      isServerAvailable.value = false;

      debugPrint('Initialize error: $e');

      if (states.isEmpty) {
        status.value = 'Cannot contact map server';
      } else {
        status.value = 'Offline mode';
      }
    } finally {
      loading.value = false;
    }
  }

  // Get installed version of a state.
  StateMap? installedVersion(String id) {
    for (final state in installed) {
      if (state.id == id) return state;
    }

    return null;
  }

  bool isInstalled(String id) {
    return installedVersion(id) != null;
  }

  // Check whether remote map has changed.
  bool hasUpdate(StateMap remote) {
    final old = installedVersion(remote.id);

    return old != null &&
        old.sha256.toLowerCase() != remote.sha256.toLowerCase();
  }

  // Download or update offline map.
  Future<void> download(StateMap map) async {
    if (downloadingId.value.isNotEmpty) return;

    downloadingId.value = map.id;
    progress.value = 0;
    status.value = 'Preparing download';

    _cancelToken = CancelToken();

    try {
      await service.downloadState(
        map,
        cancelToken: _cancelToken,
        onProgress: (p) {
          progress.value = p;
        },
        onStatus: (message) {
          status.value = message;
        },
      );

      installed.removeWhere((v) => v.id == map.id);

      installed.add(map);

      await service.saveInstalled(installed.toList());

      progress.value = 1.0;
      status.value = '';

      Get.snackbar('Download complete', '${map.name} is ready offline');
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        status.value = 'Download cancelled';
      } else {
        final statusCode = e.response?.statusCode;

        final message = statusCode != null
            ? 'HTTP $statusCode'
            : e.message ?? 'Network error';

        debugPrint('Download error: $message');
        debugPrint('Failed URL: ${e.requestOptions.uri}');

        status.value = 'Download error: $message';

        Get.snackbar('Download failed', message);
      }
    } catch (e) {
      debugPrint('Download failed: $e');

      status.value = 'Download error: $e';

      Get.snackbar('Download failed', e.toString());
    } finally {
      _cancelToken = null;
      downloadingId.value = '';
    }
  }

  // Cancel map or glyph download.
  void cancelDownload() {
    _cancelToken?.cancel('Cancelled by user');
  }

  // Open the installed map without internet.
  void open(StateMap remote) {
    final local = installedVersion(remote.id);

    if (local == null) {
      Get.snackbar(
        'Map not downloaded',
        'Please download ${remote.name} first',
      );

      return;
    }

    Get.to(() => OfflineMapPage(state: local));
  }

  // Remove downloaded map.
  Future<void> remove(StateMap state) async {
    if (downloadingId.value.isNotEmpty) return;

    try {
      await service.deleteState(state.id);

      installed.removeWhere((v) => v.id == state.id);

      await service.saveInstalled(installed.toList());

      if (!isServerAvailable.value) {
        states.removeWhere((v) => v.id == state.id);
      }

      Get.snackbar('Map removed', '${state.name} offline map deleted');
    } catch (e) {
      Get.snackbar('Delete failed', e.toString());
    }
  }

  Future<void> refreshMaps() => initialize();

  final LocationService locationService = LocationService();

  final latitude = 0.0.obs;
  final longitude = 0.0.obs;
  final isLocationEnabled = false.obs;

  Future<void> requestLocation() async {
    isLocationEnabled.value = await locationService.requestLocationPermission();
  }

  Future<void> fetchCurrentLocation() async {
    final position = await locationService.getCurrentLocation();

    if (position == null) return;

    latitude.value = position.latitude;
    longitude.value = position.longitude;
  }

  @override
  void onClose() {
    cancelDownload();
    super.onClose();
  }
}
