import 'package:flutter/material.dart';
import 'services/location_service.dart';

class LocationTestScreen extends StatefulWidget {
  const LocationTestScreen({super.key});

  @override
  State<LocationTestScreen> createState() => _LocationTestScreenState();
}

class _LocationTestScreenState extends State<LocationTestScreen> {
  String _locationStatus = "Tap button to get location";
  bool _isLoading = false;

  Future<void> _testLocation() async {
    setState(() {
      _isLoading = true;
      _locationStatus = "Getting location...";
    });

    try {
      // Test the new method
      final locationData = await LocationService.getCurrentLocationWithAddress();
      
      if (locationData != null) {
        setState(() {
          _locationStatus = """
✅ LOCATION SUCCESS!
📍 Your Coordinates: ${locationData['latitude'].toStringAsFixed(6)}, ${locationData['longitude'].toStringAsFixed(6)}
📍 Your Address: ${locationData['address']}
🎯 Accuracy: ${locationData['accuracy']} meters
""";
        });
      } else {
        setState(() {
          _locationStatus = "❌ Failed to get location - Check permissions";
        });
      }
    } catch (e) {
      setState(() {
        _locationStatus = "❌ Error: $e";
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Location Test'),
        backgroundColor: const Color(0xFF1A1D29),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Text(
                _locationStatus,
                style: const TextStyle(
                  fontSize: 16,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _testLocation,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1A1D29),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _isLoading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          SizedBox(width: 10),
                          Text('Getting Location...'),
                        ],
                      )
                    : const Text(
                        'Test Location & Geocoding',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'This will test:\n• GPS location access\n• Reverse geocoding\n• Address formatting',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}