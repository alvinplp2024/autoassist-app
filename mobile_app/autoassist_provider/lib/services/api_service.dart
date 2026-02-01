import 'dart:convert';
import 'package:http/http.dart' as http;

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
          'user_type': 'provider', // Always provider for this app
        }),
      );

      final data = safeJsonDecode(response.body);

      if (response.statusCode == 201) {
        return {
          'success': true,
          'data': data['data'],
          'message': data['message'],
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
          'message': data['message'],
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
      );

      final data = jsonDecode(response.body);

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
      return {'success': false, 'message': 'Connection error: $e'};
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

      final data = jsonDecode(response.body);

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

      final data = jsonDecode(response.body);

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

  // Get pending requests for provider
  static Future<Map<String, dynamic>> getPendingRequests({
    required String token,
  }) async {
    try {
      // Test connection first
      await _testConnection();
      
      final response = await http.get(
        Uri.parse('$baseUrl/provider/pending-requests'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      final data = safeJsonDecode(response.body);
      
      print('📊 Pending requests response: ${response.statusCode} - $data');

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': data['data'] ?? [],
          'count': data['count'] ?? 0,
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to load requests',
        };
      }
    } catch (e) {
      print('❌ Error getting pending requests: $e');
      return {
        'success': false, 
        'message': 'Cannot connect to server. Make sure:\n1. Backend server is running on port 5000\n2. Check your network connection\n3. Try restarting the app',
      };
    }
  }

  // Accept service request
  static Future<Map<String, dynamic>> acceptRequest({
    required String token,
    required String requestId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/provider/accept/$requestId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': data['data'],
          'message': data['message'] ?? 'Request accepted',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to accept request',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Start service
  static Future<Map<String, dynamic>> startService({
    required String token,
    required String requestId,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/provider/start/$requestId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Service started',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to start service',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error'};
    }
  }

  // Complete service
  static Future<Map<String, dynamic>> completeService({
    required String token,
    required String requestId,
    required double finalPrice,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/provider/complete/$requestId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'final_price': finalPrice}),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Service completed',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to complete service',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error'};
    }
  }

  // Get today stats
  static Future<Map<String, dynamic>> getTodayStats({
    required String token,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/provider/today-stats'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return jsonDecode(response.body);
  }

  // Get provider analytics
  static Future<Map<String, dynamic>> getProviderAnalytics({
    required String token,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/provider/analytics'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return jsonDecode(response.body);
  }

  // Submit bid
  static Future<Map<String, dynamic>> submitBid({
    required String token,
    required String requestId,
    required double estimatedPrice,
    required int estimatedArrivalTime,
    required String message,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/bidding/submit'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'request_id': requestId,
        'estimated_price': estimatedPrice,
        'estimated_arrival_time': estimatedArrivalTime,
        'message': message,
      }),
    );
    return jsonDecode(response.body);
  }

  // Update availability
  static Future<Map<String, dynamic>> updateAvailability({
    required String token,
    required bool isAvailable,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/provider/availability'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'is_available': isAvailable,
          'current_latitude': isAvailable ? latitude : null,
          'current_longitude': isAvailable ? longitude : null,
          'updated_at': DateTime.now().toIso8601String(),
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Availability updated',
          'data': data['data'],
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to update availability',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Get my jobs
  static Future<Map<String, dynamic>> getMyJobs({required String token}) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/provider/my-jobs'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {'success': true, 'data': data['data'], 'count': data['count']};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to fetch jobs',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error'};
    }
  }

  // Update provider profile
  static Future<Map<String, dynamic>> updateProviderProfile({
    required String token,
    String? businessName,
    String? serviceType,
    String? licenseNumber,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/profile/provider'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'business_name': businessName,
          'service_type': serviceType,
          'license_number': licenseNumber,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': data['data'],
          'message': data['message'] ?? 'Profile updated',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to update profile',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Decline request
  static Future<Map<String, dynamic>> declineRequest({
    required String token,
    required String requestId,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/provider/decline/$requestId'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        return {
          'success': true,
          'message': data['message'] ?? 'Request declined successfully',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to decline request',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Get earnings
  static Future<Map<String, dynamic>> getEarnings({
    required String token,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/provider/earnings'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      final data = jsonDecode(response.body);
      return response.statusCode == 200
          ? {'success': true, 'data': data['data']}
          : {
              'success': false,
              'message': data['message'] ?? 'Failed to load earnings',
            };
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Get provider reviews
  static Future<Map<String, dynamic>> getProviderReviews(String token) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/provider/reviews'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': data['data'],
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to load reviews',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Update provider location
  static Future<Map<String, dynamic>> updateProviderLocation({
    required String token,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/provider/location'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'current_latitude': latitude,
          'current_longitude': longitude,
          'updated_at': DateTime.now().toIso8601String(),
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Location updated',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to update location',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Clear provider location
  static Future<Map<String, dynamic>> clearProviderLocation({
    required String token,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/provider/location'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'current_latitude': null,
          'current_longitude': null,
          'is_available': false,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Location cleared',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to clear location',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }

  // Get active jobs
  static Future<Map<String, dynamic>> getActiveJobs({
    required String token,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/provider/active-jobs'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {'success': true, 'data': data['data'], 'count': data['count']};
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to fetch active jobs',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error'};
    }
  }

  // Save completion checklist
  static Future<Map<String, dynamic>> saveChecklist({
    required String token,
    required String requestId,
    required List<Map<String, dynamic>> checklist,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/provider/$requestId/checklist'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'checklist': checklist}),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Checklist saved',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to save checklist',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Connection error: $e'};
    }
  }
}