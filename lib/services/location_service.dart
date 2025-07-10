import 'package:geolocator/geolocator.dart';

class LocationService {

  static final LocationService _instance = LocationService._internal();
  factory LocationService() {
    return _instance;
  }
  LocationService._internal();

  Future<bool> handleLocationPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false; // Permission denied
      }
    }
    if (permission == LocationPermission.deniedForever) {
      return false; // Permission denied forever
    }
    return true; // Permission granted
  }

  Future<Position> getCurrentLocation() async {
    bool hasPermission = await handleLocationPermission();
    if (!hasPermission) {
      throw Exception('Location permission denied');
    }
    return await Geolocator.getCurrentPosition();
  }
}