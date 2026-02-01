import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/foundation.dart';
import 'storage_service.dart';

class ApiService {
  // ✅ Base URL configuration: hardcoded for web testing or loaded from environment
  static String get baseUrl => kIsWeb
      ? 'http://192.168.0.102:5000/api' // Hardcoded for web (must be reachable IP)
      : dotenv.env['API_BASE_URL'] ??
            'http://10.0.2.2:5000/api'; // Android emulator default

  // --- PRIVATE HELPER METHODS ---

  // Helper to generate standard headers
  static Map<String, String> _getHeaders(String? token) {
    final headers = {'Content-Type': 'application/json'};
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // Common wrapper for network calls, handling errors, decoding, and status
  static Future<Map<String, dynamic>> _fetchData(
    Future<http.Response> Function() apiCall, {
    int successStatusCode = 200,
    String defaultSuccessMessage = 'Operation successful',
  }) async {
    try {
      final response = await apiCall();
      final data = jsonDecode(response.body);

      if (response.statusCode == successStatusCode) {
        return {
          'success': true,
          // Prioritize 'data' key for backend payloads, fallback to raw response body
          'data': data['data'] ?? data,
          'message': data['message'] ?? defaultSuccessMessage,
          // Include other root level properties (like 'count', 'token')
          ...data,
        };
      } else {
        // Handle 4xx or 5xx errors
        return {
          'success': false,
          'message':
              data['message'] ??
              'Server error (Status: ${response.statusCode})',
          'statusCode': response.statusCode,
        };
      }
    } on http.ClientException {
      return {
        'success': false,
        'message': 'Network error. Please check your internet connection.',
      };
    } on FormatException {
      return {
        'success': false,
        'message': 'Invalid response format from server.',
      };
    } catch (e) {
      // General catch for unknown errors (e.g., failed parsing)
      return {
        'success': false,
        'message': 'An unexpected error occurred: ${e.runtimeType}',
      };
    }
  }

  // --- PUBLIC API METHODS ---

  // General GET method (Fixes the bug where it ignored the endpoint)
  static Future<Map<String, dynamic>> get(String endpoint) async {
    return _fetchData(() async {
      final token = await StorageService.getToken();
      return http.get(
        Uri.parse('$baseUrl/$endpoint'),
        headers: _getHeaders(token),
      );
    }, defaultSuccessMessage: 'Data fetched successfully');
  }

  // Login user (Driver/Provider)
  static Future<Map<String, dynamic>> login({
    required String phone,
    required String password,
  }) async {
    return _fetchData(
      () async => http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: _getHeaders(null),
        body: jsonEncode({'phone': phone, 'password': password}),
      ),
      defaultSuccessMessage: 'Login successful',
    );
  }

  // Admin Login
  // lib/services/api_service.dart

  // Admin Login
  static Future<Map<String, dynamic>> adminLogin({
    required String email,
    required String password,
  }) async {
    return _fetchData(
      () async => http.post(
        Uri.parse('$baseUrl/admin/login'),
        headers: _getHeaders(null),
        // FIX: Changed 'email' key to 'phone_or_email' to match backend controller
        body: jsonEncode({'phone_or_email': email, 'password': password}),
      ),
      defaultSuccessMessage: 'Admin login successful',
    );
  }

  // Get user profile
  static Future<Map<String, dynamic>> getProfile(String token) async {
    return _fetchData(
      () async =>
          http.get(Uri.parse('$baseUrl/profile'), headers: _getHeaders(token)),
      defaultSuccessMessage: 'Profile loaded',
    );
  }

  // Create service request (Driver)
  static Future<Map<String, dynamic>> createServiceRequest({
    required String token,
    required String serviceType,
    required double latitude,
    required double longitude,
    required String address,
    required String description,
    String? photoUrl,
  }) async {
    return _fetchData(
      () async => http.post(
        Uri.parse('$baseUrl/requests/create'),
        headers: _getHeaders(token),
        body: jsonEncode({
          'service_type': serviceType,
          'pickup_latitude': latitude,
          'pickup_longitude': longitude,
          'pickup_address': address,
          'description': description,
          'photo_url': photoUrl,
        }),
      ),
      successStatusCode: 201, // Expecting 201 Created
      defaultSuccessMessage: 'Request created successfully',
    );
  }

  // Get request by ID
  static Future<Map<String, dynamic>> getRequestById(
    String token,
    String requestId,
  ) async {
    return _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/requests/$requestId'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Request loaded',
    );
  }

  // Cancel request (Driver)
  static Future<Map<String, dynamic>> cancelRequest(
    String token,
    String requestId,
  ) async {
    return _fetchData(
      () async => http.put(
        Uri.parse('$baseUrl/requests/cancel/$requestId'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Request cancelled successfully',
    );
  }

  // Get pending requests for provider
  static Future<Map<String, dynamic>> getPendingRequests({
    required String token,
  }) async {
    return _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/provider/pending-requests'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Pending requests loaded',
    );
  }

  // Accept service request (Provider)
  static Future<Map<String, dynamic>> acceptRequest({
    required String token,
    required String requestId,
  }) async {
    return _fetchData(
      () async => http.put(
        Uri.parse('$baseUrl/provider/accept/$requestId'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Request accepted successfully',
    );
  }

  // Decline service request (Provider)
  static Future<Map<String, dynamic>> declineRequest({
    required String token,
    required String requestId,
  }) async {
    return _fetchData(
      () async => http.put(
        Uri.parse('$baseUrl/provider/decline/$requestId'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Request declined successfully',
    );
  }

  // Start service (Provider)
  static Future<Map<String, dynamic>> startService({
    required String token,
    required String requestId,
  }) async {
    return _fetchData(
      () async => http.put(
        Uri.parse('$baseUrl/provider/start/$requestId'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Service started successfully',
    );
  }

  // Complete service (Provider)
  static Future<Map<String, dynamic>> completeService({
    required String token,
    required String requestId,
    required double finalPrice,
  }) async {
    return _fetchData(
      () async => http.put(
        Uri.parse('$baseUrl/provider/complete/$requestId'),
        headers: _getHeaders(token),
        body: jsonEncode({'final_price': finalPrice}),
      ),
      defaultSuccessMessage: 'Service completed successfully',
    );
  }

  // Update availability (Provider)
  static Future<Map<String, dynamic>> updateAvailability({
    required String token,
    required bool isAvailable,
  }) async {
    return _fetchData(
      () async => http.put(
        Uri.parse('$baseUrl/provider/availability'),
        headers: _getHeaders(token),
        body: jsonEncode({'is_available': isAvailable}),
      ),
      defaultSuccessMessage: 'Availability updated',
    );
  }

  // Get my jobs (Provider)
  static Future<Map<String, dynamic>> getMyJobs({required String token}) async {
    return _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/provider/my-jobs'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Jobs loaded',
    );
  }

  // Update provider profile
  static Future<Map<String, dynamic>> updateProviderProfile({
    required String token,
    String? businessName,
    String? serviceType,
    String? licenseNumber,
  }) async {
    return _fetchData(
      () async => http.put(
        Uri.parse('$baseUrl/profile/provider'),
        headers: _getHeaders(token),
        body: jsonEncode({
          'business_name': businessName,
          'service_type': serviceType,
          'license_number': licenseNumber,
        }),
      ),
      defaultSuccessMessage: 'Provider profile updated',
    );
  }

  // Get provider earnings
  static Future<Map<String, dynamic>> getEarnings({
    required String token,
  }) async {
    return _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/provider/earnings'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Earnings loaded',
    );
  }

  // Get provider reviews
  static Future<Map<String, dynamic>> getProviderReviews(String token) async {
    final result = await _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/provider/reviews'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Reviews loaded',
    );

    // Custom data formatting for reviews screen
    if (result['success']) {
      final data = result['data'];
      result['data'] = {
        'reviews': data['reviews'] ?? [],
        'average': data['average_rating'] ?? 0.0,
      };
    }
    return result;
  }

  // --- ADMIN API METHODS ---

  // Admin: Get all users (Includes provider profile status for verification)
  static Future<Map<String, dynamic>> getAllUsers({
    required String token,
  }) async {
    // Corrected endpoint: /api/admin/users/all
    return _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/admin/users/all'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'All users loaded',
    );
  }

  // Admin: Approve/Reject a Provider Account
  static Future<Map<String, dynamic>> updateProviderApproval({
    required String token,
    required String userId, // Changed type to String to match UUID
    required bool
    isApproved, // Corrected parameter name to match 'is_approved' DB column
  }) async {
    // Corrected endpoint: /api/admin/providers/:id/approve
    return _fetchData(
      () async => http.put(
        Uri.parse('$baseUrl/admin/providers/$userId/approve'),
        headers: _getHeaders(token),
        body: jsonEncode({'is_approved': isApproved}), // Corrected body key
      ),
      defaultSuccessMessage: 'Provider approval status updated',
    );
  }

  // Admin: Get all requests
  static Future<Map<String, dynamic>> getAllRequests({
    required String token,
  }) async {
    // Backend route is /api/admin/requests/all, not just /requests
    return _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/admin/requests/all'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'All requests loaded',
    );
  }

  // Admin: Get SOS Alerts
  static Future<Map<String, dynamic>> getSOSAlerts({
    required String token,
  }) async {
    // Corrected endpoint: /api/admin/sos/alerts
    return _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/admin/sos/alerts'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'SOS alerts loaded',
    );
  }

  // Admin: Get Analytics data (assuming this is correct for now)
  // Admin: Get Dashboard Statistics
  static Future<Map<String, dynamic>> getDashboardStats({
    required String token,
  }) async {
    // Corrected endpoint: /api/admin/analytics/stats
    return _fetchData(
      () async => http.get(
        Uri.parse('$baseUrl/admin/analytics/stats'),
        headers: _getHeaders(token),
      ),
      defaultSuccessMessage: 'Dashboard analytics loaded',
    );
  }
}
