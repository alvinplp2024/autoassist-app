import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'storage_service.dart';

class ProfileService {
  static final String baseUrl =
      dotenv.env['API_BASE_URL'] ?? 'http://localhost:5000';

  static Future<Map<String, dynamic>?> fetchProfile() async {
    final token = await StorageService.getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/profile'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to fetch profile');
    }
  }

  static Future<bool> updateProfile(Map<String, dynamic> updates) async {
    final token = await StorageService.getToken();
    final response = await http.put(
      Uri.parse('$baseUrl/profile'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(updates),
    );

    return response.statusCode == 200;
  }
}
