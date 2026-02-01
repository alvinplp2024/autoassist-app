import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import '../../constants/colors.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:url_launcher/url_launcher.dart';

class TrackRequestScreen extends StatefulWidget {
  final String requestId;

  const TrackRequestScreen({super.key, required this.requestId});

  @override
  State<TrackRequestScreen> createState() => _TrackRequestScreenState();
}

class _TrackRequestScreenState extends State<TrackRequestScreen> {
  Map<String, dynamic>? _requestData;
  bool _isLoading = true;
  Timer? _pollTimer;

  GoogleMapController? _mapController;
  LatLng? _providerLocation;
  LatLng? _userLocation;
  Set<Polyline> _polylines = {};
  Set<Marker> _markers = {};
  String? _eta;

  // Replace with your real Google Directions API Key if you want real polylines.
  // If you don't have it or do not want to enable Directions, we gracefully fallback to distance-based ETA.
  static const String googleDirectionsApiKey = 'YOUR_GOOGLE_DIRECTIONS_API_KEY';

  final Map<String, Map<String, dynamic>> _statusInfo = {
    'pending': {
      'label': 'Finding Provider',
      'description': 'Searching for nearby service providers...',
      'color': AppColors.warning,
      'icon': Icons.search,
    },
    'accepted': {
      'label': 'Provider En Route',
      'description': 'Provider is on the way to your location',
      'color': AppColors.info,
      'icon': Icons.directions_car,
    },
    'in_progress': {
      'label': 'Service In Progress',
      'description': 'Provider is working on your vehicle',
      'color': AppColors.primary,
      'icon': Icons.build,
    },
    'completed': {
      'label': 'Service Completed',
      'description': 'Service has been completed successfully',
      'color': AppColors.success,
      'icon': Icons.check_circle,
    },
    'cancelled': {
      'label': 'Request Cancelled',
      'description': 'This service request was cancelled',
      'color': AppColors.error,
      'icon': Icons.cancel,
    },
  };

  @override
  void initState() {
    super.initState();
    _loadRequestDetails();
    _startPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (_requestData?['status'] != 'completed' &&
          _requestData?['status'] != 'cancelled') {
        await _loadRequestDetails(showLoading: false);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _loadRequestDetails({bool showLoading = true}) async {
    if (showLoading) {
      setState(() {
        _isLoading = true;
      });
    }

    final token = await StorageService.getToken();
    final result = await ApiService.getRequestById(token!, widget.requestId);

    if (result['success']) {
      setState(() {
        _requestData = result['data'];
        _isLoading = false;
      });

      // After setting request data, try to extract locations and update map/ETA.
      await _processLocationsFromRequest();

      // 👇 If request is completed, show rating dialog once
      // Check if provider has completed but driver hasn't

      // When both have confirmed → show rating
      if (_requestData?['status'] == 'completed' &&
          _requestData?['driver_completed'] == true) {
        Future.delayed(const Duration(milliseconds: 600), () {
          _showRatingDialog();
        });
      }
    } else {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result['message'] ?? 'Error')));
      }
    }
  }

  /// Parses provider/user locations from several possible response shapes.
  Future<void> _processLocationsFromRequest() async {
    if (_requestData == null) return;

    LatLng? userLoc;
    LatLng? providerLoc;

    final r = _requestData!;

    // 1) Pickup location stored directly on request
    if (r.containsKey('pickup_latitude') && r.containsKey('pickup_longitude')) {
      final lat = _toDouble(r['pickup_latitude']);
      final lng = _toDouble(r['pickup_longitude']);
      if (lat != null && lng != null) userLoc = LatLng(lat, lng);
    }

    // 2) pickup_location as nested object: { lat: .., lng: .. } or { latitude, longitude }
    if (userLoc == null && r.containsKey('pickup_location')) {
      final pl = r['pickup_location'];
      if (pl is Map) {
        final lat = _toDouble(pl['lat'] ?? pl['latitude']);
        final lng = _toDouble(pl['lng'] ?? pl['longitude']);
        if (lat != null && lng != null) userLoc = LatLng(lat, lng);
      }
    }

    // Provider: try provider-specific fields (many possible shapes)
    // a) If backend provided provider_location object
    if (r.containsKey('provider_location')) {
      final pl = r['provider_location'];
      if (pl is Map) {
        final lat = _toDouble(pl['lat'] ?? pl['latitude']);
        final lng = _toDouble(pl['lng'] ?? pl['longitude']);
        if (lat != null && lng != null) providerLoc = LatLng(lat, lng);
      }
    }

    // b) provider_current coords from joined provider_profiles (common names used)
    if (providerLoc == null) {
      final lat = _toDouble(
        r['current_latitude'] ??
            r['provider_latitude'] ??
            r['provider_current_latitude'],
      );
      final lng = _toDouble(
        r['current_longitude'] ??
            r['provider_longitude'] ??
            r['provider_current_longitude'],
      );
      if (lat != null && lng != null) providerLoc = LatLng(lat, lng);
    }

    // c) Some backends might return provider's profile nested under 'provider' key
    if (providerLoc == null &&
        r.containsKey('provider') &&
        r['provider'] is Map) {
      final p = r['provider'];
      final lat = _toDouble(p['current_latitude'] ?? p['latitude']);
      final lng = _toDouble(p['current_longitude'] ?? p['longitude']);
      if (lat != null && lng != null) providerLoc = LatLng(lat, lng);
    }

    // If we got locations, set markers & compute ETA/route
    if (mounted) {
      setState(() {
        _userLocation = userLoc;
        _providerLocation = providerLoc;
      });

      if (_userLocation != null && _providerLocation != null) {
        _markers = {
          Marker(
            markerId: const MarkerId('user'),
            position: _userLocation!,
            infoWindow: const InfoWindow(title: 'Your Location'),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueRed,
            ),
          ),
          Marker(
            markerId: const MarkerId('provider'),
            position: _providerLocation!,
            infoWindow: InfoWindow(
              title: _requestData?['provider_name'] ?? 'Provider',
            ),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueBlue,
            ),
          ),
        };

        // animate camera to include both
        WidgetsBinding.instance.addPostFrameCallback((_) => _animateToBounds());

        // attempt to get polyline and ETA
        await _updatePolylineAndETA();
      }
    }
  }

  double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    if (v is String) {
      return double.tryParse(v);
    }
    return null;
  }

  Future<void> _animateToBounds() async {
    if (_mapController == null ||
        _providerLocation == null ||
        _userLocation == null)
      return;

    final south = min(_providerLocation!.latitude, _userLocation!.latitude);
    final north = max(_providerLocation!.latitude, _userLocation!.latitude);
    final west = min(_providerLocation!.longitude, _userLocation!.longitude);
    final east = max(_providerLocation!.longitude, _userLocation!.longitude);

    final bounds = LatLngBounds(
      southwest: LatLng(south, west),
      northeast: LatLng(north, east),
    );

    final cameraUpdate = CameraUpdate.newLatLngBounds(bounds, 80);
    try {
      await _mapController!.animateCamera(cameraUpdate);
    } catch (e) {
      // Sometimes animateCamera with bounds throws if map not ready — just center on user
      await _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(_userLocation!, 14),
      );
    }
  }

  /// Attempts to get route polyline via Google Directions (requires API key).
  /// If no route is available or API key not set, fall back to computing straight-line ETA.
  Future<void> _updatePolylineAndETA() async {
    if (_providerLocation == null || _userLocation == null) return;

    _polylines = {};
    _eta = null;

    // Try Directions API via flutter_polyline_points if API key present
    if (googleDirectionsApiKey.isNotEmpty &&
        googleDirectionsApiKey != 'AIzaSyAR90akBVwNiT7snl5PsUU1bOdzrZIUGpA') {
      try {
        PolylinePoints polylinePoints = PolylinePoints(
          apiKey: googleDirectionsApiKey,
        );
        PolylineResult result = await polylinePoints.getRouteBetweenCoordinates(
          request: PolylineRequest(
            origin: PointLatLng(
              _providerLocation!.latitude,
              _providerLocation!.longitude,
            ),
            destination: PointLatLng(
              _userLocation!.latitude,
              _userLocation!.longitude,
            ),
            mode: TravelMode.driving,
          ),
        );

        if (result.points.isNotEmpty) {
          List<LatLng> polylineCoordinates = result.points
              .map((p) => LatLng(p.latitude, p.longitude))
              .toList();

          setState(() {
            _polylines = {
              Polyline(
                polylineId: const PolylineId('route'),
                points: polylineCoordinates,
                color: Colors.blue,
                width: 5,
              ),
            };
          });

          // Estimate ETA by route length (very rough): sum distances between poly points
          double meters = 0;
          for (int i = 0; i < polylineCoordinates.length - 1; i++) {
            meters +=
                _distanceBetween(
                  polylineCoordinates[i],
                  polylineCoordinates[i + 1],
                ) *
                1000;
          }
          final minutes = max(
            1,
            (meters / 1000) / 40 * 60,
          ).round(); // assume 40 km/h average
          setState(() => _eta = '$minutes min');
          return;
        }
      } catch (e) {
        // ignore and fallback to haversine ETA
      }
    }

    // Fallback: compute straight-line distance and estimate ETA
    final km = _distanceBetween(_providerLocation!, _userLocation!);
    final speedKmh = 40; // conservative average
    final minutes = max(1, (km / speedKmh * 60).round());
    setState(() => _eta = '$minutes min');
  }

  /// Haversine distance in kilometers between two LatLng points
  double _distanceBetween(LatLng a, LatLng b) {
    const R = 6371.0; // Earth's radius km
    final lat1 = _degToRad(a.latitude);
    final lat2 = _degToRad(b.latitude);
    final dLat = _degToRad(b.latitude - a.latitude);
    final dLon = _degToRad(b.longitude - a.longitude);

    final h =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(h), sqrt(1 - h));
    return R * c;
  }

  double _degToRad(double deg) => deg * pi / 180;

  Future<void> _cancelRequest() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Request'),
        content: const Text(
          'Are you sure you want to cancel this service request?\n\n'
          'If a provider has already accepted, they may have started traveling to you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final token = await StorageService.getToken();
    final result = await ApiService.cancelRequest(token!, widget.requestId);

    if (!mounted) return;

    if (result['success']) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message']),
          backgroundColor: AppColors.success,
        ),
      );
      _loadRequestDetails();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Cancel failed'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _callProvider() async {
    final phone =
        _requestData?['provider_phone'] ??
        _requestData?['provider_phone_number'] ??
        _requestData?['phone'];
    if (phone == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Provider phone not available')),
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone.toString());
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open dialer')));
    }
  }

  Future<void> _messageProvider() async {
    final phone =
        _requestData?['provider_phone'] ??
        _requestData?['provider_phone_number'] ??
        _requestData?['phone'];
    if (phone == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Provider phone not available')),
      );
      return;
    }
    final uri = Uri(scheme: 'sms', path: phone.toString());
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open SMS app')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _requestData == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Track Request')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final status = (_requestData?['status'] ?? 'pending')
        .toString()
        .toLowerCase();

    final statusConfig = _statusInfo[status] ?? _statusInfo['pending']!;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Track Request'),
        backgroundColor: statusConfig['color'],
        actions: [
          if (status == 'pending' || status == 'accepted')
            IconButton(
              icon: const Icon(Icons.cancel_outlined),
              onPressed: _cancelRequest,
              tooltip: 'Cancel Request',
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadRequestDetails(showLoading: false),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              _buildStatusHeader(statusConfig),
              const SizedBox(height: 16),
              if (_requestData?['provider_name'] != null) ...[
                _buildProviderCard(),
                const SizedBox(height: 16),
              ],
              // show map when locations exist
              if (_providerLocation != null && _userLocation != null) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _buildMap(),
                ),
                const SizedBox(height: 16),
              ],
              _buildRequestDetails(),
              const SizedBox(height: 16),
              _buildTimeline(),

              // 👇 ADD THIS BLOCK HERE
              if (_requestData?['status'] == 'pending' ||
                  _requestData?['status'] == 'accepted') ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ElevatedButton.icon(
                    onPressed: _cancelRequest,
                    icon: const Icon(Icons.cancel, color: Colors.white),
                    label: const Text(
                      'Cancel Request',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
              // 👆 END OF NEW BLOCK

              // 🟢 ADD THIS HERE
              if (_requestData?['provider_completed'] == true &&
                  _requestData?['driver_completed'] != true) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ElevatedButton.icon(
                    onPressed: _confirmCompletion,
                    icon: const Icon(Icons.check_circle, color: Colors.white),
                    label: const Text(
                      'Confirm Completion',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
              // 🟢 END OF NEW BLOCK
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusHeader(Map<String, dynamic> config) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: config['color'],
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(config['icon'], size: 40, color: Colors.white),
          ),
          const SizedBox(height: 16),
          Text(
            config['label'],
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            config['description'],
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  /// Fully rewritten provider card: name, rating, ETA and action buttons.
  Widget _buildProviderCard() {
    final providerName = _requestData?['provider_name'] ?? 'Provider';
    final providerRating =
        _requestData?['provider_rating']?.toString() ?? 'N/A';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: AppColors.primary.withOpacity(0.1),
            child: Text(
              providerName.substring(0, 1).toUpperCase(),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  providerName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.star, color: AppColors.warning, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      providerRating,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (_eta != null)
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'ETA: $_eta',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _callProvider,
                      icon: const Icon(Icons.phone),
                      label: const Text('Call'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: AppColors.background,
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _messageProvider,
                      icon: const Icon(Icons.message),
                      label: const Text('Message'),
                    ),
                    const SizedBox(width: 8),
                    if (_requestData?['status'] == 'accepted' ||
                        _requestData?['status'] == 'in_progress')
                      ElevatedButton.icon(
                        onPressed: () {
                          // TODO: Open chat screen if implemented
                        },
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Chat'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.info,
                          foregroundColor: AppColors.background,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestDetails() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Request Details',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          _buildDetailRow(
            Icons.build,
            'Service Type',
            _requestData?['service_type']?.toString().toUpperCase() ?? 'N/A',
          ),
          const Divider(height: 24),
          _buildDetailRow(
            Icons.location_on,
            'Location',
            _requestData?['pickup_address'] ?? 'N/A',
          ),
          const Divider(height: 24),
          _buildDetailRow(
            Icons.description,
            'Description',
            _requestData?['description'] ?? 'No description provided',
          ),
          if (_requestData?['estimated_price'] != null) ...[
            const Divider(height: 24),
            _buildDetailRow(
              Icons.attach_money,
              'Estimated Price',
              '\$${_requestData!['estimated_price']}',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTimeline() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Request Timeline',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          _buildTimelineItem(
            'Request Created',
            _requestData?['requested_at']?.toString(),
            isCompleted: true,
          ),
          if (_requestData?['accepted_at'] != null)
            _buildTimelineItem(
              'Provider Accepted',
              _requestData?['accepted_at']?.toString(),
              isCompleted: true,
            ),
          if (_requestData?['started_at'] != null)
            _buildTimelineItem(
              'Service Started',
              _requestData?['started_at']?.toString(),
              isCompleted: true,
            ),
          if (_requestData?['completed_at'] != null)
            _buildTimelineItem(
              'Service Completed',
              _requestData?['completed_at']?.toString(),
              isCompleted: true,
            ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(
    String label,
    String? timestamp, {
    bool isCompleted = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isCompleted ? AppColors.success : Colors.grey.shade300,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isCompleted ? Icons.check : Icons.circle,
              size: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isCompleted
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
                if (timestamp != null)
                  Text(
                    _formatTimestamp(timestamp),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(String timestamp) {
    try {
      final dt = DateTime.parse(timestamp);
      return '${dt.day}/${dt.month}/${dt.year} at ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return timestamp;
    }
  }

  Widget _buildMap() {
    if (_providerLocation == null || _userLocation == null) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return SizedBox(
      height: 250,
      child: GoogleMap(
        initialCameraPosition: CameraPosition(target: _userLocation!, zoom: 14),
        markers: _markers,
        polylines: _polylines,
        myLocationEnabled: true,
        myLocationButtonEnabled: true,
        onMapCreated: (controller) {
          _mapController = controller;
          // animate to show both when map ready
          _animateToBounds();
        },
      ),
    );
  }

  Future<void> _showRatingDialog() async {
    double rating = 5;
    TextEditingController feedbackController = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Rate Your Provider'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('How was your service experience?'),
              const SizedBox(height: 16),
              // ⭐ Star rating bar
              StatefulBuilder(
                builder: (context, setStateSB) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final starIndex = index + 1;
                      return IconButton(
                        onPressed: () =>
                            setStateSB(() => rating = starIndex.toDouble()),
                        icon: Icon(
                          starIndex <= rating ? Icons.star : Icons.star_border,
                          color: const Color.fromARGB(255, 1, 164, 96),
                          size: 32,
                        ),
                      );
                    }),
                  );
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: feedbackController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Write feedback (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Skip'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );

    if (submitted == true) {
      await _submitRating(rating, feedbackController.text.trim());
    }
  }

  Future<void> _submitRating(double rating, String feedback) async {
    final token = await StorageService.getToken();

    final result = await ApiService.submitRating(
      token!,
      widget.requestId,
      rating,
      feedback,
    );

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you for your feedback!')),
      );
      if (mounted) {
        Navigator.pop(context); // go back to previous screen
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? 'Failed to submit rating')),
      );
    }
  }

  Future<void> _confirmCompletion() async {
    final token = await StorageService.getToken();
    final result = await ApiService.confirmCompletion(token!, widget.requestId);

    if (!mounted) return;

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Service marked as completed.')),
      );
      // Refresh data and show rating dialog
      await _loadRequestDetails(showLoading: false);
      _showRatingDialog();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Failed to confirm completion'),
        ),
      );
    }
  }
}
