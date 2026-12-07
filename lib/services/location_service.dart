import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
  
class LocationService {
  Future<bool> requestLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        Get.snackbar(
          'Location Disabled',
          'Please enable GPS to access your location',
        );

        await Geolocator.openLocationSettings();
        return false;
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        Get.snackbar('Permission Denied', 'Location permission is required');
        return false;
      }

      if (permission == LocationPermission.deniedForever) {
        Get.snackbar(
          'Permission Required',
          'Please enable location permission from app settings',
        );

        await Geolocator.openAppSettings();
        return false;
      }

      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (e) {
      Get.snackbar('Location Error', e.toString());
      return false;
    }
  }

  Future<Position?> getCurrentLocation() async {
    if (!await requestLocationPermission()) return null;

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 30),
        ),
      );
    } catch (e) {
      Get.snackbar('Location Error', e.toString());
      return null;
    }
  }
}
