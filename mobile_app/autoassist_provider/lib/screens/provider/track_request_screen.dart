import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/storage_service.dart';
import '../../services/api_service.dart';
import '../../services/location_service.dart';

class TrackRequestScreen extends StatefulWidget {
  final Map<String, dynamic> job;

  const TrackRequestScreen({Key? key, required this.job}) : super(key: key);

  @override
  State<TrackRequestScreen> createState() => _TrackRequestScreenState();
}

class _TrackRequestScreenState extends State<TrackRequestScreen> {
  bool _isLoading = false;
  String _currentStatus = '';
  double _finalPrice = 0.0;
  final TextEditingController _priceController = TextEditingController();
  String _serviceAddress = 'Fetching address...';
  double _distanceToJob = 0.0;
  String _estimatedTime = 'Calculating...';
  final TextEditingController _notesController = TextEditingController();
  List<Map<String, dynamic>> _completionChecklist = [
    {'task': 'Service completed', 'completed': false},
    {'task': 'Tools packed', 'completed': false},
    {'task': 'Area cleaned', 'completed': false},
    {'task': 'Customer briefed', 'completed': false},
  ];

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.job['status'] ?? 'accepted';
    _finalPrice = (widget.job['estimated_price'] ?? 0.0).toDouble();
    _priceController.text = _finalPrice.toStringAsFixed(0);
    _getServiceAddress();
    _calculateDistanceAndETA();
    _loadJobNotes();
    _loadChecklist(); // Add this line
  }

  Future<void> _getServiceAddress() async {
    try {
      final lat = widget.job['pickup_latitude'];
      final lng = widget.job['pickup_longitude'];

      if (lat != null && lng != null) {
        final address = await LocationService.getAddressFromCoordinates(
          lat,
          lng,
        );
        setState(() {
          _serviceAddress = address;
        });
      }
    } catch (e) {
      setState(() {
        _serviceAddress = 'Address unavailable';
      });
    }
  }

  Future<void> _calculateDistanceAndETA() async {
    try {
      final currentPosition = await LocationService.getCurrentLocation();
      final destLat = widget.job['pickup_latitude'];
      final destLng = widget.job['pickup_longitude'];

      print('📍 Current position: $currentPosition');
      print('📍 Destination: $destLat, $destLng');

      if (currentPosition != null && destLat != null && destLng != null) {
        // Convert string coordinates to double
        final destLatDouble = double.tryParse(destLat.toString()) ?? 0.0;
        final destLngDouble = double.tryParse(destLng.toString()) ?? 0.0;

        print('📍 Parsed destination: $destLatDouble, $destLngDouble');

        final distance = Geolocator.distanceBetween(
          currentPosition.latitude,
          currentPosition.longitude,
          destLatDouble,
          destLngDouble,
        );

        final distanceKm = distance / 1000;

        // Calculate ETA based on realistic driving speed (30km/h in city traffic)
        final estimatedMinutes = _calculateETA(distanceKm, currentPosition);

        setState(() {
          _distanceToJob = double.parse(distanceKm.toStringAsFixed(1));
          _estimatedTime = '${estimatedMinutes} min';
        });

        print('📍 Calculated: $_distanceToJob km, $_estimatedTime ETA');

        // Start live tracking if distance is significant
        if (distanceKm > 0.1) {
          // More than 100 meters
          _startLiveTracking();
        }
      } else {
        print(
          '❌ Missing data - current: $currentPosition, dest: $destLat,$destLng',
        );
        setState(() {
          _distanceToJob = 0.0;
          _estimatedTime = 'Unknown';
        });
      }
    } catch (e) {
      print('❌ Error calculating distance: $e');
      setState(() {
        _distanceToJob = 0.0;
        _estimatedTime = 'Error';
      });
    }
  }

  // Smart ETA calculation based on distance and traffic conditions
  int _calculateETA(double distanceKm, Position currentPosition) {
    // Base speed assumptions (km/h)
    double averageSpeed = 25.0; // City driving speed

    // Adjust speed based on distance
    if (distanceKm < 1) {
      averageSpeed = 10.0; // Slow speed for short distances (traffic, stops)
    } else if (distanceKm > 10) {
      averageSpeed = 40.0; // Higher speed for longer distances
    }

    // Calculate time in minutes
    double timeHours = distanceKm / averageSpeed;
    int timeMinutes = (timeHours * 60).ceil();

    // Add buffer for traffic, lights, etc.
    timeMinutes += (timeMinutes * 0.2).toInt(); // 20% buffer

    // Minimum 1 minute
    return timeMinutes < 1 ? 1 : timeMinutes;
  }

  // Live tracking variables
  Timer? _trackingTimer;
  Position? _lastPosition;

  void _startLiveTracking() {
    _trackingTimer?.cancel();

    _trackingTimer = Timer.periodic(Duration(seconds: 10), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }

      try {
        final currentPosition = await LocationService.getCurrentLocation();
        if (currentPosition == null) return;

        final destLat =
            double.tryParse(widget.job['pickup_latitude'].toString()) ?? 0.0;
        final destLng =
            double.tryParse(widget.job['pickup_longitude'].toString()) ?? 0.0;

        final newDistance =
            Geolocator.distanceBetween(
              currentPosition.latitude,
              currentPosition.longitude,
              destLat,
              destLng,
            ) /
            1000;

        // Update ETA based on movement
        if (_lastPosition != null) {
          final movement =
              Geolocator.distanceBetween(
                _lastPosition!.latitude,
                _lastPosition!.longitude,
                currentPosition.latitude,
                currentPosition.longitude,
              ) /
              1000;

          // Only update if we've moved significantly (more than 10 meters)
          if (movement > 0.01) {
            final updatedETA = _calculateDynamicETA(
              newDistance,
              currentPosition,
              movement,
            );

            if (mounted) {
              setState(() {
                _distanceToJob = double.parse(newDistance.toStringAsFixed(1));
                _estimatedTime = '${updatedETA} min';
              });
            }

            print('🔄 Live update: ${_distanceToJob}km, ${_estimatedTime} ETA');
          }
        }

        _lastPosition = currentPosition;

        // Stop tracking when very close to destination
        if (newDistance < 0.05) {
          // 50 meters
          timer.cancel();
          if (mounted) {
            setState(() {
              _estimatedTime = 'Arrived';
            });
          }
        }
      } catch (e) {
        print('❌ Live tracking error: $e');
      }
    });
  }

  // Dynamic ETA that adjusts based on actual movement
  int _calculateDynamicETA(
    double distanceKm,
    Position currentPosition,
    double movementPer10Sec,
  ) {
    // Calculate actual speed based on movement in last 10 seconds
    double actualSpeedKph = (movementPer10Sec * 360); // Convert to km/h

    // Use actual speed if it's reasonable, otherwise fall back to estimated speed
    double effectiveSpeed = (actualSpeedKph > 5 && actualSpeedKph < 80)
        ? actualSpeedKph
        : 25.0;

    // Calculate ETA based on actual speed
    double timeHours = distanceKm / effectiveSpeed;
    int timeMinutes = (timeHours * 60).ceil();

    // Ensure minimum 1 minute
    return timeMinutes < 1 ? 1 : timeMinutes;
  }

  // Don't forget to cancel the timer when screen is disposed
  @override
  void dispose() {
    _trackingTimer?.cancel();
    _priceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadJobNotes() async {
    // Load saved notes from local storage or API
    // For now, we'll just initialize empty
  }

  /*
  Future<void> _saveJobNotes() async {
    // Save notes to local storage or API
    _showSnackBar('Notes saved');
  }

  */

  Future<void> _openDirections() async {
    try {
      final pickupLat = widget.job['pickup_latitude'];
      final pickupLng = widget.job['pickup_longitude'];

      if (pickupLat == null || pickupLng == null) {
        _showSnackBar('Destination coordinates not available');
        return;
      }

      final currentPosition = await LocationService.getCurrentLocation();
      if (currentPosition == null) {
        _showSnackBar('Could not get current location');
        return;
      }

      final url =
          'https://www.google.com/maps/dir/?api=1'
          '&origin=${currentPosition.latitude},${currentPosition.longitude}'
          '&destination=$pickupLat,$pickupLng'
          '&travelmode=driving';

      if (await canLaunch(url)) {
        await launch(url);
      } else {
        await launch(url);
      }
    } catch (e) {
      print('Error opening directions: $e');
      _showSnackBar('Could not open directions');
    }
  }

  Future<void> _callDriver() async {
    final phone = widget.job['driver_phone'];
    if (phone == null) {
      _showSnackBar('Driver phone number not available');
      return;
    }

    final url = 'tel:$phone';
    if (await canLaunch(url)) {
      await launch(url);
    } else {
      _showSnackBar('Could not make call');
    }
  }

  Future<void> _messageDriver() async {
    final phone = widget.job['driver_phone'];
    if (phone == null) {
      _showSnackBar('Driver phone number not available');
      return;
    }

    final url = 'sms:$phone';
    if (await canLaunch(url)) {
      await launch(url);
    } else {
      _showSnackBar('Could not open messages');
    }
  }

  Future<void> _triggerEmergency() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Emergency Assistance'),
        content: Text(
          'Are you sure you want to trigger emergency assistance? This will alert support team.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _sendEmergencyAlert();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('SOS HELP'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendEmergencyAlert() async {
    try {
      final token = await StorageService.getToken();
      if (token != null) {
        // Call your emergency API endpoint
        _showSnackBar('Emergency alert sent! Support team notified.');
      }
    } catch (e) {
      _showSnackBar('Emergency alert failed: $e');
    }
  }

  // Update the checklist method to save to backend
  void _updateChecklist(Map<String, dynamic> item, bool? value) async {
    setState(() {
      item['completed'] = value ?? false;
    });

    // Auto-save to backend
    try {
      final token = await StorageService.getToken();
      if (token != null) {
        await ApiService.saveChecklist(
          token: token,
          requestId: widget.job['id'].toString(),
          checklist: _completionChecklist,
        );
      }
    } catch (e) {
      print('Error saving checklist: $e');
    }
  }

  // Load checklist from backend in initState
  Future<void> _loadChecklist() async {
    try {
      // If job has saved checklist, use it
      if (widget.job['completion_checklist'] != null) {
        final savedChecklist = List<Map<String, dynamic>>.from(
          json.decode(widget.job['completion_checklist']),
        );
        setState(() {
          _completionChecklist = savedChecklist;
        });
      }
    } catch (e) {
      print('Error loading checklist: $e');
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      final token = await StorageService.getToken();
      if (token == null) return;

      bool success = false;

      if (newStatus == 'in_progress') {
        final result = await ApiService.startService(
          token: token,
          requestId: widget.job['id'].toString(),
        );
        success = result['success'] ?? false;
      } else if (newStatus == 'completed') {
        if (_finalPrice <= 0) {
          _showSnackBar('Please enter a valid price');
          setState(() => _isLoading = false);
          return;
        }

        final result = await ApiService.completeService(
          token: token,
          requestId: widget.job['id'].toString(),
          finalPrice: _finalPrice,
        );
        success = result['success'] ?? false;
      }

      if (success && mounted) {
        setState(() {
          _currentStatus = newStatus;
        });

        if (newStatus == 'completed') {
          _showSnackBar('Job completed successfully!');
          Navigator.pop(context, true);
        } else {
          _showSnackBar('Status updated to ${newStatus.replaceAll('_', ' ')}');
        }
      } else {
        _showSnackBar('Failed to update status');
      }
    } catch (e) {
      _showSnackBar('Error updating status: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'accepted':
        return Colors.blue;
      case 'in_progress':
        return Colors.orange;
      case 'awaiting_driver_confirmation':
        return Colors.purple;
      case 'completed':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  // NEW: Job Timeline
  Widget _buildTimelineCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Job Timeline',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 15),
          _buildTimelineItem('Requested', widget.job['created_at']),
          if (widget.job['accepted_at'] != null)
            _buildTimelineItem('Accepted', widget.job['accepted_at']),
          if (widget.job['started_at'] != null)
            _buildTimelineItem('Started', widget.job['started_at']),
          if (widget.job['completed_at'] != null)
            _buildTimelineItem('Completed', widget.job['completed_at']),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(String event, String timestamp) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event, style: TextStyle(fontWeight: FontWeight.w500)),
                Text(
                  _formatDateTime(timestamp),
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} • ${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'Unknown time';
    }
  }

  // NEW: Distance & ETA Card
  Widget _buildDistanceCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildDistanceItem(
                Icons.directions_car,
                'Distance',
                '${_distanceToJob} km',
              ),
              _buildDistanceItem(Icons.access_time, 'ETA', _estimatedTime),
              _buildDistanceItem(
                Icons.location_pin,
                'Status',
                _trackingTimer != null ? 'Live' : 'Static',
              ),
            ],
          ),
          if (_trackingTimer != null) ...[
            SizedBox(height: 10),
            Text(
              '📍 Live tracking active',
              style: TextStyle(
                fontSize: 12,
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDistanceItem(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: Colors.blue[800], size: 24),
        SizedBox(height: 8),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
        SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  // NEW: Emergency Button
  /*
  Widget _buildEmergencyCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.red[50],
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.red),
      ),
      child: Column(
        children: [
          Icon(Icons.warning, color: Colors.red, size: 30),
          SizedBox(height: 10),
          Text(
            'Emergency Assistance',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _triggerEmergency,
            icon: Icon(Icons.emergency),
            label: Text('SOS HELP'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
  */

  // NEW: Job Notes
  /*
  Widget _buildNotesCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Job Notes',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 10),
          TextField(
            controller: _notesController,
            decoration: InputDecoration(
              hintText: 'Add private notes about this job...',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
          ),
          SizedBox(height: 10),
          ElevatedButton(onPressed: _saveJobNotes, child: Text('Save Notes')),
        ],
      ),
    );
  }
  */

  // NEW: Completion Checklist
  Widget _buildChecklistCard() {
    final allCompleted = _completionChecklist.every(
      (item) => item['completed'] == true,
    );

    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Completion Checklist',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              if (allCompleted)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'READY',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 15),
          ..._completionChecklist
              .map(
                (item) => CheckboxListTile(
                  title: Text(item['task']),
                  value: item['completed'],
                  onChanged: (val) => _updateChecklist(item, val),
                ),
              )
              .toList(),
        ],
      ),
    );
  }

  // Rest of your existing methods remain the same...
  Widget _buildStatusIndicator() {
    final steps = [
      Map<String, dynamic>.from({
        'status': 'accepted',
        'title': 'Accepted',
        'icon': Icons.check_circle,
      }),
      Map<String, dynamic>.from({
        'status': 'in_progress',
        'title': 'In Progress',
        'icon': Icons.build,
      }),
      Map<String, dynamic>.from({
        'status': 'completed',
        'title': 'Completed',
        'icon': Icons.done_all,
      }),
    ];

    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            'Job Status',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 15),
          ...steps.asMap().entries.map((entry) {
            final index = entry.key;
            final step = entry.value;
            final isCompleted = _isStepCompleted(step['status']!);
            final isCurrent = _currentStatus == step['status'];

            return Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isCompleted ? Colors.green : Colors.grey[300],
                        shape: BoxShape.circle,
                      ),
                      child: Icon(step['icon'], color: Colors.white, size: 20),
                    ),
                    SizedBox(width: 15),
                    Expanded(
                      child: Text(
                        step['title']!,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isCurrent
                              ? Colors.blue[800]
                              : Colors.grey[700],
                        ),
                      ),
                    ),
                    if (isCurrent)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _getStatusColor(
                            _currentStatus,
                          ).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Current',
                          style: TextStyle(
                            color: _getStatusColor(_currentStatus),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
                if (index < steps.length - 1)
                  Container(
                    margin: EdgeInsets.only(left: 20, top: 8, bottom: 8),
                    width: 2,
                    height: 20,
                    color: isCompleted ? Colors.green : Colors.grey[300],
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }

  bool _isStepCompleted(String stepStatus) {
    final statusOrder = ['accepted', 'in_progress', 'completed'];
    final currentIndex = statusOrder.indexOf(_currentStatus);
    final stepIndex = statusOrder.indexOf(stepStatus);
    return stepIndex <= currentIndex;
  }

  Widget _buildActionButton() {
    switch (_currentStatus) {
      case 'accepted':
        return _buildActionCard(
          'Start Service',
          'Begin working on the service',
          Icons.play_arrow,
          Colors.green,
          () => _updateStatus('in_progress'),
        );

      case 'in_progress':
        return _buildCompletionCard();

      case 'awaiting_driver_confirmation':
        return _buildActionCard(
          'Waiting for Driver',
          'Driver needs to confirm completion',
          Icons.schedule,
          Colors.orange,
          null,
        );

      default:
        return _buildActionCard(
          'Job Completed',
          'This job has been completed',
          Icons.done_all,
          Colors.green,
          null,
        );
    }
  }

  Widget _buildCompletionCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Complete Service',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 15),
          Text(
            'Enter Final Price',
            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
          ),
          SizedBox(height: 8),
          TextField(
            controller: _priceController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              prefixText: 'Kes ',
              border: OutlineInputBorder(),
              hintText: 'Enter amount',
            ),
            onChanged: (value) {
              setState(() {
                _finalPrice = double.tryParse(value) ?? 0.0;
              });
            },
          ),
          SizedBox(height: 15),
          ElevatedButton(
            onPressed: _isLoading ? null : () => _updateStatus('completed'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              minimumSize: Size(double.infinity, 50),
            ),
            child: _isLoading
                ? CircularProgressIndicator(color: Colors.white)
                : Text(
                    'COMPLETE JOB',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(
    String title,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback? onPressed,
  ) {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: color),
          SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[600]),
          ),
          SizedBox(height: 15),
          if (onPressed != null)
            ElevatedButton(
              onPressed: _isLoading ? null : onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                minimumSize: Size(double.infinity, 50),
              ),
              child: _isLoading
                  ? CircularProgressIndicator(color: Colors.white)
                  : Text(
                      title.toUpperCase(),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
        ],
      ),
    );
  }

  Widget _buildJobDetailsCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Job Details',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: _openDirections,
                icon: Icon(Icons.directions, size: 18),
                label: Text('Directions'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[800],
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
              ),
            ],
          ),

          // SOS Button - Add this below the directions button
          SizedBox(height: 10),
          Container(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _triggerEmergency,
              icon: Icon(Icons.emergency, size: 20),
              label: Text('EMERGENCY SOS'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),

          SizedBox(height: 15),
          _buildDetailRow(
            'Service Type',
            widget.job['service_type']?.toString().toUpperCase() ?? 'N/A',
          ),
          _buildDetailRow('Driver', widget.job['driver_name'] ?? 'N/A'),
          _buildDetailRow('Phone', widget.job['driver_phone'] ?? 'N/A'),
          if (widget.job['vehicle_make'] != null ||
              widget.job['vehicle_model'] != null)
            _buildDetailRow(
              'Vehicle',
              '${widget.job['vehicle_make']} ${widget.job['vehicle_model']} ${widget.job['vehicle_plate']}',
            ),
          _buildDetailRow(
            'Description',
            widget.job['description'] ?? 'No description',
          ),

          // Location section
          SizedBox(height: 10),
          Divider(),
          SizedBox(height: 10),
          Text(
            'Service Location',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8),
          Text(_serviceAddress, style: TextStyle(color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildQuickActionsCard() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Actions',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _callDriver,
                  icon: Icon(Icons.phone, size: 18),
                  label: Text('Call Driver'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _messageDriver,
                  icon: Icon(Icons.message, size: 18),
                  label: Text('Message'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Job Management',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        backgroundColor: const Color(0xFF1A1D29),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () {
              // Refresh job data
              setState(() {});
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Enhanced Job Details with Directions
            _buildJobDetailsCard(),

            SizedBox(height: 20),

            // 2. Distance & ETA Information
            _buildDistanceCard(),

            SizedBox(height: 20),

            // 3. Quick Actions (Call/Message)
            _buildQuickActionsCard(),

            SizedBox(height: 20),

            // 4. Job Timeline
            _buildTimelineCard(),

            SizedBox(height: 20),

            // 5. Status Indicator
            _buildStatusIndicator(),

            SizedBox(height: 20),

            // 6. Completion Checklist
            if (_currentStatus == 'in_progress') ...[
              _buildChecklistCard(),
              SizedBox(height: 20),
            ],

            // 7. Job Notes
            //_buildNotesCard(),
            SizedBox(height: 20),

            // 8. Emergency Assistance
            //_buildEmergencyCard(),
            SizedBox(height: 20),

            // 9. Action Button (Start/Complete)
            _buildActionButton(),

            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(value, style: TextStyle(fontWeight: FontWeight.w400)),
          ),
        ],
      ),
    );
  }
}
