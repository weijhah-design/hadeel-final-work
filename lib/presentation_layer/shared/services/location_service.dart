import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class LocationService {
  /// Determines the current position of the device.
  static Future<LatLng?> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return null;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return null;
    }

    try {
      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      return LatLng(position.latitude, position.longitude);
    } catch (e) {
      return null;
    }
  }

  /// Reverse Geocoding: Coordinate -> Address
  static Future<String?> getAddressFromLatLng(LatLng position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        // Construct a readable address
        final address = [
          if (place.street != null && place.street!.isNotEmpty) place.street,
          if (place.subLocality != null && place.subLocality!.isNotEmpty)
            place.subLocality,
          if (place.locality != null && place.locality!.isNotEmpty)
            place.locality,
        ].join(', ');
        return address.isNotEmpty ? address : 'موقع غير معروف';
      }
    } catch (e) {
      return null;
    }
    return null;
  }

  /// Geocoding: Address -> Coordinate with Arabic support and fallbacks
  static Future<LatLng?> getLatLngFromAddress(String address) async {
    final cleanQuery = address.trim();
    if (cleanQuery.isEmpty) return null;

    final normalized = _normalizeArabic(cleanQuery);

    // 1. Try exact search (normalized)
    LatLng? pos = await _tryGeocode(normalized);
    if (pos != null) return pos;

    // 2. Fallback: Append city context (Jeddah)
    pos = await _tryGeocode("$normalized، جدة");
    if (pos != null) return pos;

    // 3. Fallback: Append country context (Saudi Arabia)
    pos = await _tryGeocode("$normalized، المملكة العربية السعودية");
    return pos;
  }

  static Future<LatLng?> _tryGeocode(String query) async {
    try {
      List<Location> locations = await locationFromAddress(query);
      if (locations.isNotEmpty) {
        return LatLng(locations[0].latitude, locations[0].longitude);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static String _normalizeArabic(String text) {
    return text
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .trim();
  }

  static const LatLng defaultLocation = LatLng(21.4858, 39.1925); // Jeddah
}
