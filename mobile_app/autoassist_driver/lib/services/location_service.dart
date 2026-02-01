import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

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
        timeLimit: const Duration(seconds: 10),
      );
    } catch (e) {
      print('Error getting location: $e');
      return null;
    }
  }

  // Convert coordinates to address (reverse geocoding)
  static Map<String, double>? parseCoordinates(String coords) {
    try {
      final regex = RegExp(
        r"Lat:\s*([-+]?[0-9]*\.?[0-9]+),\s*Lng:\s*([-+]?[0-9]*\.?[0-9]+)",
      );
      final match = regex.firstMatch(coords);
      if (match != null && match.groupCount == 2) {
        return {
          "lat": double.parse(match.group(1)!),
          "lng": double.parse(match.group(2)!),
        };
      }
    } catch (e) {
      print("Error parsing coordinates: $e");
    }
    return null;
  }

  // Get address from coordinates using multiple geocoding services
  static Future<String> getAddressFromCoordinates(
    double lat,
    double lng,
  ) async {
    // Try multiple geocoding services for better accuracy
    final List<String> geocodingUrls = [
      "https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&zoom=18&addressdetails=1",
      "https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lng&localityLanguage=en",
    ];
    
    for (String apiUrl in geocodingUrls) {
      try {
        final response = await http.get(
          Uri.parse(apiUrl),
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': 'AutoAssist Mobile App',
          },
        ).timeout(const Duration(seconds: 6));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          String address = '';
          
          // Handle OpenStreetMap Nominatim response
          if (data['display_name'] != null) {
            List<String> parts = data['display_name'].toString().split(', ');
            
            // Extract specific location components
            List<String> specificParts = [];
            
            for (String part in parts) {
              // Skip vague administrative divisions
              if (!_isVagueLocation(part)) {
                specificParts.add(part);
                if (specificParts.length >= 3) break; // Limit to 3 specific parts
              }
            }
            
            address = specificParts.isNotEmpty ? specificParts.join(', ') : parts.take(3).join(', ');
          }
          // Handle BigDataCloud response
          else {
            List<String> addressParts = [];
            
            if (data['locality'] != null && data['locality'].toString().isNotEmpty) {
              addressParts.add(data['locality']);
            }
            if (data['city'] != null && data['city'].toString().isNotEmpty) {
              addressParts.add(data['city']);
            }
            
            address = addressParts.join(', ');
          }
          
          if (address.isNotEmpty && address.length > 5) {
            return address;
          }
        }
      } catch (e) {
        print("Geocoding service failed: $e");
        continue;
      }
    }
    
    return _getLocationFallback(lat, lng);
  }
  
  // Filter out vague administrative locations
  static bool _isVagueLocation(String location) {
    final vague = [
      'sub-county', 'county', 'division', 'location', 'sublocation',
      'ward', 'constituency', 'district', 'province', 'region'
    ];
    
    return vague.any((v) => location.toLowerCase().contains(v));
  }

  // Provide meaningful fallback location names based on coordinates
  static String _getLocationFallback(double lat, double lng) {
    // Kenya coordinates range
    if (lat >= -4.7 && lat <= 5.0 && lng >= 33.9 && lng <= 41.9) {
      if (lat >= -1.3 && lat <= -1.2 && lng >= 36.7 && lng <= 37.0) {
        return "Nairobi Area, Kenya";
      } else if (lat >= -4.1 && lat <= -3.9 && lng >= 39.6 && lng <= 39.7) {
        return "Mombasa Area, Kenya";
      } else {
        return "Kenya";
      }
    }
    
    // Default fallback with general location
    return "Current Location";
  }
}
