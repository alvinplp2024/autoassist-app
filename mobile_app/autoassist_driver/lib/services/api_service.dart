import 'dart:convert';
import 'package:http/http.dart' as http;
import 'storage_service.dart';

class ApiService {
  // Try multiple possible URLs for different environments
  static const List<String> _possibleUrls = [
    'http://192.168.0.102:5000/api', // Your actual IP address
    'http://10.0.2.2:5000/api',      // Android emulator default
    'http://127.0.0.1:5000/api',     // Localhost alternative
  ];
  
  static String baseUrl = 'http://192.168.0.102:5000/api'; // Use your actual IP
  
  // Test connection to find working URL
  static Future<void> _testConnection() async {
    for (String url in _possibleUrls) {
      try {
        // Remove /api from URL for health check since health endpoint is at root
        String healthUrl = url.replaceAll('/api', '');
        final response = await http.get(
          Uri.parse('$healthUrl/health'),
          headers: {'Content-Type': 'application/json'},
        ).timeout(const Duration(seconds: 3));
        
        if (response.statusCode == 200) {
          baseUrl = url;
          print('✅ Connected to: $url');
          return;
        }
      } catch (e) {
        print('❌ Failed to connect to: $url - $e');
        continue;
      }
    }
    print('⚠️ No working server found, using default: ${_possibleUrls[0]}');
  }

  // Helper function to parse JSON safely
  static Map<String, dynamic> safeJsonDecode(String body) {
    try {
      return jsonDecode(body);
    } catch (e) {
      return {"success": false, "message": "Invalid server response"};
    }
  }

  // Register user
  static Future<Map<String, dynamic>> register({
    required String phone,
    required String fullName,
    required String password,
    String? email,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': phone,
          'email': email ?? '',
          'password': password,
          'full_name': fullName,
          'user_type': 'driver',
        }),
      );

      final data = safeJsonDecode(response.body);

      if (response.statusCode == 201) {
        return {
          'success': true,
          'data': data['data'],
          'message': data['message'] ?? 'Registration successful',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Registration failed',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection error. Please check your internet connection.',
      };
    }
  }

  // Login user
  static Future<Map<String, dynamic>> login({
    required String phone,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phone': phone, 'password': password}),
      );

      final data = safeJsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': data['data'],
          'message': data['message'] ?? 'Login successful',
        };
      } else {
        return {'success': false, 'message': data['message'] ?? 'Login failed'};
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection error. Please check your internet connection.',
      };
    }
  }

  // Get user profile
  static Future<Map<String, dynamic>> getProfile(String token) async {
    if (token.isEmpty) {
      return {'success': false, 'message': 'Token not found'};
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/profile'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = safeJsonDecode(response.body);

      if (response.statusCode == 200) {
        return {'success': true, 'data': data['data']};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to fetch profile',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error'};
    }
  }

  // Create service request
  // Bidding system methods
  static Future<Map<String, dynamic>> getBidsForRequest({
    required String token,
    required String requestId,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/bidding/request/$requestId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return json.decode(response.body);
  }

  // Enhanced driver API methods
  static Future<Map<String, dynamic>> getNearbyProviders({
    required String token,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/driver/nearby-providers'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return json.decode(response.body);
  }

  static Future<Map<String, dynamic>> getDriverStats({
    required String token,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/driver/stats'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return json.decode(response.body);
  }

  static Future<Map<String, dynamic>> getMyRequests({
    required String token,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/requests/my-requests'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return json.decode(response.body);
  }

  static Future<Map<String, dynamic>> getWalletData({
    required String token,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/driver/wallet'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return json.decode(response.body);
  }

  static Future<Map<String, dynamic>> acceptBid({
    required String token,
    required String bidId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/bidding/accept/$bidId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return json.decode(response.body);
  }

  static Future<Map<String, dynamic>> createServiceRequest({
    required String token,
    required String serviceType,
    required double latitude,
    required double longitude,
    required String address,
    required String description,
    String? severity,
    String? photoUrl,
  }) async {
    try {
      // Test connection first
      await _testConnection();
      
      final response = await http.post(
        Uri.parse('$baseUrl/requests/create'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'service_type': serviceType,
          'pickup_latitude': latitude,
          'pickup_longitude': longitude,
          'pickup_address': address,
          'description': description,
          'photo_url': photoUrl,
        }),
      ).timeout(const Duration(seconds: 10));

      final data = safeJsonDecode(response.body);

      if (response.statusCode == 201) {
        return {
          'success': true,
          'data': data['data'],
          'message': data['message'] ?? 'Request created successfully',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to create request',
        };
      }
    } catch (e) {
      return {
        'success': false, 
        'message': 'Cannot connect to server. Make sure:\n1. Backend server is running on port 5000\n2. Check your network connection\n3. Try restarting the app',
      };
    }
  }

  // Get current active request for driver
  static Future<Map<String, dynamic>> getCurrentRequest(String token) async {
    try {
      await _testConnection();
      
      final response = await http.get(
        Uri.parse('$baseUrl/requests/current'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      final data = safeJsonDecode(response.body);

      if (response.statusCode == 200) {
        return {'success': true, 'data': data['data']};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'No active request found',
        };
      }
    } catch (e) {
      return {
        'success': false, 
        'message': 'Cannot connect to server. Make sure:\n1. Backend server is running on port 5000\n2. Check your network connection\n3. Try restarting the app',
      };
    }
  }

  // Get request by ID
  static Future<Map<String, dynamic>> getRequestById(
    String token,
    String requestId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/requests/$requestId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = safeJsonDecode(response.body);

      if (response.statusCode == 200) {
        return {'success': true, 'data': data['data']};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to fetch request',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error'};
    }
  }

  // Cancel request
  static Future<Map<String, dynamic>> cancelRequest(
    String token,
    String requestId,
  ) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/requests/cancel/$requestId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = safeJsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Request cancelled',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to cancel request',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error'};
    }
  }

  // Complete driver profile
  static Future<Map<String, dynamic>> completeDriverProfile({
    required String fullName,
    required String phone,
    required String email,
    required String licenseNumber,
    required String vehicleMake,
    required String vehicleModel,
    required String vehicleYear,
    required String vehiclePlate,
  }) async {
    try {
      final token = await StorageService.getToken();
      final url = '$baseUrl/profile';

      print('🚀 completeDriverProfile URL: $url');
      print('🔑 Token: $token');

      final response = await http.put(
        Uri.parse(url),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "full_name": fullName,
          "phone": phone,
          "email": email,
          "license_number": licenseNumber,
          "vehicle_make": vehicleMake,
          "vehicle_model": vehicleModel,
          "vehicle_year": vehicleYear,
          "vehicle_plate": vehiclePlate,
        }),
      );

      print('📡 Response status: ${response.statusCode}');
      print('📄 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'message': data['message'] ?? 'Profile completed successfully',
        };
      } else {
        return {'success': false, 'message': 'Failed: ${response.body}'};
      }
    } catch (e) {
      print('❌ Exception: $e');
      return {
        'success': false,
        'message': 'Connection error. Please check your internet connection.',
      };
    }
  }

  // Check driver profile
  static Future<Map<String, dynamic>> checkDriverProfile() async {
    final token = await StorageService.getToken();

    if (token == null || token.isEmpty) {
      return {
        'success': false,
        'message': 'Token not found',
        'hasProfile': false,
      };
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/driver-profile/me'),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      print("checkDriverProfile status: ${response.statusCode}");
      print("checkDriverProfile body: ${response.body}");

      final data = safeJsonDecode(response.body);

      return {
        'success': response.statusCode == 200,
        'data': data['data'] ?? null,
        'message': data['message'] ?? 'Failed to fetch driver profile',
        'hasProfile': response.statusCode == 200,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection error',
        'hasProfile': false,
      };
    }
  }

  static Future<Map<String, dynamic>> submitRating(
    String token,
    String requestId,
    double rating,
    String feedback,
  ) async {
    try {
      final url = Uri.parse('$baseUrl/reviews'); // ✅ NOT /api/reviews
      print('🔹 Sending rating to: $url');

      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'request_id': requestId,
          'rating': rating,
          'comment': feedback,
        }),
      );

      print('🔹 Response code: ${response.statusCode}');
      print('🔹 Response body: ${response.body}');

      if (response.statusCode == 201) {
        return {'success': true, 'message': 'Review submitted successfully'};
      } else {
        final data = jsonDecode(response.body);
        return {'success': false, 'message': data['message'] ?? 'Error'};
      }
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  Future<List<dynamic>> fetchActiveRequests() async {
    final token =
        await StorageService.getToken(); // Your token retrieval method
    final response = await http.get(
      Uri.parse('$baseUrl/driver/active'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['activeRequests'] ?? [];
    } else {
      throw Exception('Failed to fetch active requests');
    }
  }

  // Verify if token is still valid
  static Future<Map<String, dynamic>> verifyToken(String token) async {
    final url = Uri.parse(
      '$baseUrl/auth/verify-token',
    ); // Adjust endpoint if needed

    final response = await http.get(
      url,
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      return {'success': false};
    }
  }

  //driver to confirm completion
  static Future<Map<String, dynamic>> confirmCompletion(
    String token,
    String requestId,
  ) async {
    try {
      final url = Uri.parse('$baseUrl/requests/$requestId/confirm-completion');
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);
      return data;
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }
}
