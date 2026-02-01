import 'package:flutter/material.dart';
import 'services/api_service.dart';
import 'services/storage_service.dart';
import 'services/location_service.dart';

class DebugScreen extends StatefulWidget {
  const DebugScreen({super.key});

  @override
  State<DebugScreen> createState() => _DebugScreenState();
}

class _DebugScreenState extends State<DebugScreen> {
  String _debugInfo = "Tap buttons to test functionality";
  bool _isLoading = false;

  Future<void> _testEverything() async {
    setState(() {
      _isLoading = true;
      _debugInfo = "Testing all functionality...\n\n";
    });

    try {
      // 1. Test token
      final token = await StorageService.getToken();
      _updateDebug("✅ Token: ${token != null ? 'Found' : 'Missing'}");
      
      if (token == null) {
        _updateDebug("❌ No token - please login first");
        return;
      }

      // 2. Test profile
      final profile = await ApiService.getProfile(token);
      _updateDebug("Profile API: ${profile['success'] ? '✅' : '❌'}");
      if (profile['success']) {
        final data = profile['data'];
        _updateDebug("  - Service Type: ${data['service_type']}");
        _updateDebug("  - Approved: ${data['is_approved']}");
        _updateDebug("  - Available: ${data['is_available']}");
      }

      // 3. Test location
      final location = await LocationService.getCurrentLocationWithAddress();
      _updateDebug("Location: ${location != null ? '✅' : '❌'}");
      if (location != null) {
        _updateDebug("  - Coords: ${location['latitude']}, ${location['longitude']}");
        _updateDebug("  - Address: ${location['address']}");
      }

      // 4. Test requests
      final requests = await ApiService.getPendingRequests(token: token);
      _updateDebug("Requests API: ${requests['success'] ? '✅' : '❌'}");
      _updateDebug("  - Count: ${requests['count'] ?? 0}");
      if (!requests['success']) {
        _updateDebug("  - Error: ${requests['message']}");
      }

      // 5. Test server connection
      _updateDebug("\n🔗 Testing server URLs:");
      for (String url in ['http://192.168.0.102:5000', 'http://10.0.2.2:5000', 'http://127.0.0.1:5000']) {
        try {
          final response = await ApiService.getProfile(token);
          _updateDebug("  $url: ${response['success'] ? '✅' : '❌'}");
        } catch (e) {
          _updateDebug("  $url: ❌ $e");
        }
      }

    } catch (e) {
      _updateDebug("❌ Test failed: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _updateDebug(String message) {
    setState(() {
      _debugInfo += "$message\n";
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Debug & Fix'),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _debugInfo,
                    style: const TextStyle(
                      color: Colors.green,
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _testEverything,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('🔧 FIX ALL ISSUES', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}