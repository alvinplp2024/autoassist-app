import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class LocationService {
  // Check if location services are enabled
  static Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  // Check location permissions
  static Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  // Request location permissions
  static Future<LocationPermission> requestPermission() async {
    return await Geolocator.requestPermission();
  }

  // Get current position
  static Future<Position?> getCurrentLocation() async {
    bool serviceEnabled = await isLocationServiceEnabled();

    if (!serviceEnabled) {
      return null;
    }

    LocationPermission permission = await checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await requestPermission();
      if (permission == LocationPermission.denied) {
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return null;
    }

    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (e) {
      print('❌ Error getting location: $e');
      // Try with lower accuracy if high accuracy fails
      try {
        return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 10),
        );
      } catch (e2) {
        print('❌ Error getting location with medium accuracy: $e2');
        return null;
      }
    }
  }

  static Future<String> getAddressFromCoordinates(
    double lat,
    double lng,
  ) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(lat, lng);
      
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        
        // Simple address building - avoid Plus Codes
        List<String> parts = [];
        
        // Add street if it's not a Plus Code
        if (place.street != null && 
            place.street!.isNotEmpty && 
            !place.street!.contains('+') &&
            !place.street!.contains('Unnamed')) {
          parts.add(place.street!);
        }
        
        // Add locality/area
        if (place.locality != null && place.locality!.isNotEmpty) {
          parts.add(place.locality!);
        }
        
        // Add administrative area (like Nairobi)
        if (place.administrativeArea != null && place.administrativeArea!.isNotEmpty) {
          parts.add(place.administrativeArea!);
        }
        
        if (parts.isNotEmpty) {
          return parts.join(', ');
        }
      }
    } catch (e) {
      print('❌ Geocoding error: $e');
    }
    
    // Simple fallback for Nairobi area
    if (lat >= -1.5 && lat <= -1.0 && lng >= 36.5 && lng <= 37.2) {
      return "Nairobi, Kenya";
    }
    
    return "${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}";
  }
  
  // Get current location with address
  static Future<Map<String, dynamic>?> getCurrentLocationWithAddress() async {
    try {
      Position? position = await getCurrentLocation();
      if (position == null) return null;
      
      String address = await getAddressFromCoordinates(
        position.latitude, 
        position.longitude
      );
      
      return {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'address': address,
        'accuracy': position.accuracy,
      };
    } catch (e) {
      print('❌ Error getting location with address: $e');
      return null;
    }
  }
}