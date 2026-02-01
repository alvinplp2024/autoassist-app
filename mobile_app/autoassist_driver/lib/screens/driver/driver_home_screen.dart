import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../constants/colors.dart';
import '../../services/storage_service.dart';
import '../../services/location_service.dart';
import '../../services/api_service.dart';
import 'request_service_screen.dart';
import 'service_history_screen.dart';
import 'driver_profile_screen.dart';
import 'track_request_screen.dart';
import 'bidding_screen.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  Map<String, dynamic>? _userData;
  bool _isLoading = true;
  bool _useCurrentLocation = true;
  String _currentAddress = "Fetching location...";
  Position? _currentPosition;
  bool _locationError = false;
  final _manualLocationController = TextEditingController();

  late Future<List<dynamic>> _activeRequestsFuture;
  Timer? _refreshTimer;

  IO.Socket? socket;
  bool _hasNewSOSUpdate = false;

  final socketUrl = dotenv.env['SOCKET_SERVER_URL'] ?? 'http://localhost:5000';

  // ... rest of the services list stays the same ...

  final List<ServiceType> _services = [
    ServiceType(
      id: 'mechanic',
      name: 'Mechanic',
      icon: Icons.build_circle,
      color: AppColors.mechanic,
      description: 'Repairs & Maintenance',
    ),
    ServiceType(
      id: 'fuel',
      name: 'Fuel',
      icon: Icons.local_gas_station,
      color: AppColors.fuel,
      description: 'Fuel Delivery',
    ),
    ServiceType(
      id: 'towing',
      name: 'Towing',
      icon: Icons.local_shipping,
      color: AppColors.towing,
      description: 'Vehicle Towing',
    ),
    ServiceType(
      id: 'tire',
      name: 'Tire',
      icon: Icons.album,
      color: AppColors.tire,
      description: 'Tire Services',
    ),
    ServiceType(
      id: 'carwash',
      name: 'Car Wash',
      icon: Icons.water_drop,
      color: AppColors.carwash,
      description: 'Mobile Wash',
    ),
    ServiceType(
      id: 'battery',
      name: 'Battery',
      icon: Icons.battery_charging_full,
      color: AppColors.battery,
      description: 'Jump Start',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _getCurrentLocation();
    _loadActiveRequests();
    _initSocket();

    // 🔁 Auto refresh every 10 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _loadActiveRequests();
    });
  }

  void _loadActiveRequests() {
    setState(() {
      _activeRequestsFuture = _fetchActiveRequests();
    });
  }

  void _initSocket() {
    socket = IO.io(
      socketUrl, // 👈 use your server IP
      <String, dynamic>{
        'transports': ['websocket'],
        'autoConnect': true,
      },
    );

    socket!.on('connect', (_) {
      print('✅ Connected to SOS updates');
    });

    socket!.on('sos_update', (data) {
      print('🚨 SOS Update received: $data');
      setState(() {
        _hasNewSOSUpdate = true;
      });
    });

    socket!.on('new_sos_alert', (data) {
      print('🚨 New SOS alert created: $data');
      setState(() {
        _hasNewSOSUpdate = true;
      });
    });
  }

  @override
  void dispose() {
    _manualLocationController.dispose();
    _refreshTimer?.cancel();
    socket?.disconnect();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final user = await StorageService.getUser();
    setState(() {
      _userData = user;
      _isLoading = false;
    });
  }

  void _getCurrentLocation() async {
    setState(() {
      _currentAddress = "Fetching location...";
      _locationError = false;
    });

    try {
      final position = await LocationService.getCurrentLocation();

      if (position == null) {
        setState(() {
          _currentAddress = "Location unavailable";
          _locationError = true;
        });
        return;
      }

      final address = await LocationService.getAddressFromCoordinates(
        position.latitude,
        position.longitude,
      );

      setState(() {
        _currentAddress = address;
      });
    } catch (e) {
      setState(() {
        _currentAddress = "Error getting location";
        _locationError = true;
      });
    }
  }

  void _showManualLocationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Location Manually'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _manualLocationController,
              decoration: const InputDecoration(
                labelText: 'Address',
                hintText: 'e.g., Thika Rd, Nairobi',
                prefixIcon: Icon(Icons.location_on),
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            Text(
              'Enter your current location or where you need service',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_manualLocationController.text.isNotEmpty) {
                setState(() {
                  _useCurrentLocation = false;
                  _currentAddress = _manualLocationController.text;
                });
                Navigator.pop(context);
                _manualLocationController.clear();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color.fromARGB(255, 14, 99, 38),
            ),
            child: const Text('Set Location'),
          ),
        ],
      ),
    );
  }

  // Rest of the build method stays the same until _buildLocationCard()

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF1A1D29),
        body: Center(
          child: Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
                ),
                const SizedBox(height: 20),
                Text(
                  'Loading AutoAssist...',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      drawer: _buildEnterpriseDrawer(),
      body: SafeArea(
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                _buildEnterpriseAppBar(),
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      _buildEnterpriseLocationCard(),
                      const SizedBox(height: 24),
                      _buildEnterpriseQuickStats(),
                      const SizedBox(height: 24),
                      _buildEnterpriseServicesSection(),
                      const SizedBox(height: 24),
                      _buildEnterpriseActiveRequestsSection(),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ],
            ),
            _buildEnterpriseSOSButton(),
          ],
        ),
      ),
    );
  }

  // Updated location card with working functionality
  Widget _buildEnterpriseLocationCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF3B82F6).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.location_on,
                  color: Color(0xFF3B82F6),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Service Location',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937),
                ),
              ),
              const Spacer(),
              Switch(
                value: _useCurrentLocation,
                onChanged: (value) {
                  setState(() {
                    _useCurrentLocation = value;
                  });
                  if (_useCurrentLocation) {
                    _getCurrentLocation();
                  }
                },
                activeColor: const Color(0xFF3B82F6),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _locationError
                  ? const Color(0xFFEF4444).withOpacity(0.1)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _locationError
                    ? const Color(0xFFEF4444).withOpacity(0.3)
                    : const Color(0xFFE5E7EB),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _locationError ? Icons.location_off : Icons.my_location,
                  color: _locationError ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _currentAddress == "Fetching location..."
                      ? const Row(
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
                              ),
                            ),
                            SizedBox(width: 12),
                            Text(
                              'Acquiring location...',
                              style: TextStyle(
                                color: Color(0xFF6B7280),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          _currentAddress,
                          style: TextStyle(
                            color: _locationError
                                ? const Color(0xFFEF4444)
                                : const Color(0xFF374151),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                ),
                if (_locationError)
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Color(0xFFEF4444)),
                    onPressed: _getCurrentLocation,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _showManualLocationDialog,
              icon: const Icon(Icons.edit_location, size: 18),
              label: const Text('Enter Custom Location'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF3B82F6),
                side: const BorderSide(color: Color(0xFF3B82F6)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Keep all other widget methods exactly as they were
  // (I'm including them for completeness)

  SliverAppBar _buildEnterpriseAppBar() {
    return SliverAppBar(
      expandedHeight: 120,
      floating: false,
      pinned: true,
      backgroundColor: AppColors.primary,
      leading: Builder(
        builder: (context) => IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
      actions: [
        Stack(
          children: [
            IconButton(
              icon: const Icon(
                Icons.notifications_outlined,
                color: Colors.white,
              ),
              onPressed: _showSOSProgressDialog,
            ),
            if (_hasNewSOSUpdate)
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8.0),
          child: CircleAvatar(
            backgroundColor: Colors.white,
            child: IconButton(
              icon: const Icon(
                Icons.person,
                color: AppColors.primary,
                size: 20,
              ),
              onPressed: () {},
            ),
          ),
        ),
      ],

      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primary, AppColors.primaryDark],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(60, 20, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text(
                    'Hello,',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  Text(
                    _userData?['full_name']?.split(' ')[0] ?? 'Driver',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Where do you need help today?',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEnterpriseQuickStats() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildStatCard(
              'Wallet Balance',
              '\$12.50',
              Icons.account_balance_wallet,
              AppColors.success,
              () {},
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildStatCard(
              'Reward Points',
              '120',
              Icons.star,
              AppColors.accent,
              () {},
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const Spacer(),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnterpriseServicesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Select Service',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: _services.length,
            itemBuilder: (context, index) =>
                _buildServiceCard(_services[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildServiceCard(ServiceType service) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => RequestServiceScreen(
              serviceType: service.id,
              serviceName: service.name,
              serviceColor: service.color,
              latitude: _currentPosition?.latitude,
              longitude: _currentPosition?.longitude,
              address: _currentAddress,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: service.color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(service.icon, size: 26, color: service.color),
            ),
            const SizedBox(height: 10),
            Text(
              service.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              service.description,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnterpriseActiveRequestsSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Active Requests',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ServiceHistoryScreen(),
                    ),
                  );
                },
                child: const Text(
                  'View History',
                  style: TextStyle(color: Colors.blue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Responsive container (no fixed height)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: FutureBuilder<List<dynamic>>(
              future: _activeRequestsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                } else if (snapshot.hasError) {
                  return const Center(
                    child: Text(
                      'Error fetching requests',
                      style: TextStyle(color: Colors.red),
                    ),
                  );
                } else if (snapshot.data == null || snapshot.data!.isEmpty) {
                  return _buildNoActiveRequestsPlaceholder();
                }

                final requests = snapshot.data!;

                return ListView.separated(
                  shrinkWrap: true,
                  physics:
                      const NeverScrollableScrollPhysics(), // Avoid scroll conflicts
                  itemCount: requests.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final request = requests[index];

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          request['service_type'],
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(request['pickup_address']),
                            const SizedBox(height: 4),
                            Text(
                              "Status: ${request['status']}",
                              style: TextStyle(
                                color: request['status'] == "pending"
                                    ? Colors.orange
                                    : request['status'] == "accepted"
                                    ? Colors.blue
                                    : Colors.green,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () {
                          final requestId = request['id'] ?? request['request_id'];
                          final status = request['status'];
                          
                          if (status == 'pending') {
                            // Navigate to bidding screen to see providers
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => BiddingScreen(
                                  requestId: requestId,
                                  serviceType: request['service_type'],
                                ),
                              ),
                            ).then((_) => _loadActiveRequests());
                          } else {
                            // Navigate to track screen for accepted/in-progress requests
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => TrackRequestScreen(
                                  requestId: requestId,
                                ),
                              ),
                            ).then((_) => _loadActiveRequests());
                          }
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<List<dynamic>> _fetchActiveRequests() async {
    try {
      final token = await StorageService.getToken();
      if (token == null) return [];
      
      final result = await ApiService.getCurrentRequest(token);
      if (result['success'] && result['data'] != null) {
        return [result['data']];
      }
      return [];
    } catch (e) {
      print('Error fetching active requests: $e');
      return [];
    }
  }

  Widget _buildNoActiveRequestsPlaceholder() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              'No active requests',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'Select a service above to get started',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnterpriseSOSButton() {
    return Positioned(
      right: 20,
      bottom: 20,
      child: FloatingActionButton.extended(
        onPressed: _showSOSDialog,
        backgroundColor: AppColors.error,
        icon: const Icon(Icons.sos, size: 24),
        label: const Text(
          'SOS',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        elevation: 6,
      ),
    );
  }

  void _showSOSDialog() async {
    final reasons = ['medical', 'safety', 'dispute', 'accident', 'other'];
    String? selectedReason;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Emergency SOS'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Select the type of emergency:'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: selectedReason,
                items: reasons
                    .map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(r.toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  selectedReason = value;
                },
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                if (selectedReason == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please select a reason')),
                  );
                  return;
                }
                Navigator.pop(context);
                await _sendSOS(selectedReason!);
              },
              icon: const Icon(Icons.sos),
              label: const Text('Send SOS'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            ),
          ],
        );
      },
    );
  }

  Future<void> _sendSOS(String reason) async {
    try {
      // 1️⃣ Get location permission and coordinates
      LocationPermission permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission denied')),
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final token = await StorageService.getToken();
      final apiUrl = "${ApiService.baseUrl}/sos/create";

      // 2️⃣ Send POST request
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'latitude': position.latitude,
          'longitude': position.longitude,
          'reason': reason,
        }),
      );

      // 3️⃣ Handle response
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🚨 SOS alert sent successfully')),
        );
      } else {
        final error = jsonDecode(response.body);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: ${error['message']}')));
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error sending SOS: $e')));
    }
  }

  Future<void> _showSOSProgressDialog() async {
    setState(() {
      _hasNewSOSUpdate = false;
    });

    final token = await StorageService.getToken(); // your JWT storage method
    final url = Uri.parse('${ApiService.baseUrl}/sos/my-alerts');

    try {
      final response = await http.get(
        url,
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final alerts = data['alerts'] ?? [];

        if (alerts.isEmpty) {
          _showAlertDialog("SOS Alerts", "No active SOS alerts right now.");
        } else {
          _showSOSListDialog(alerts);
        }
      } else {
        _showAlertDialog("Error", "Failed to load SOS alerts.");
      }
    } catch (e) {
      _showAlertDialog("Error", "Unable to connect to the server.");
    }
  }

  void _showAlertDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  void _showSOSListDialog(List<dynamic> alerts) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Active SOS Alerts"),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: alerts.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, index) {
              final a = alerts[index];
              return ListTile(
                title: Text("Reason: ${a['reason']}"),
                subtitle: Text("Status: ${a['status']}"),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () {
                  Navigator.pop(context);
                  _showSOSDetails(a);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  void _showSOSDetails(dynamic alert) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("SOS Details"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Reason: ${alert['reason']}"),
            const SizedBox(height: 6),
            Text("Status: ${alert['status']}"),
            const SizedBox(height: 6),
            Text("Alerted At: ${alert['alerted_at']}"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  Widget _buildEnterpriseDrawer() {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                ),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: Colors.white,
                    child: Text(
                      _userData?['full_name']?.substring(0, 1).toUpperCase() ??
                          'D',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _userData?['full_name'] ?? 'Driver',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _userData?['phone'] ?? '',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _buildDrawerItem(Icons.history, 'Service History', () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ServiceHistoryScreen(),
                      ),
                    );
                  }),

                  _buildDrawerItem(
                    Icons.account_balance_wallet,
                    'Wallet & Payments',
                    () {},
                  ),
                  _buildDrawerItem(Icons.directions_car, 'My Vehicles', () {}),
                  _buildDrawerItem(Icons.person, 'Profile Settings', () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DriverProfileScreen(),
                      ),
                    );
                  }),
                  _buildDrawerItem(Icons.help_outline, 'Help & Support', () {}),
                  _buildDrawerItem(
                    Icons.info_outline,
                    'About AutoAssist',
                    () {},
                  ),
                  const Divider(),
                  _buildDrawerItem(Icons.logout, 'Logout', () async {
                    await StorageService.clearAll();
                    if (!mounted) return;
                    Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil('/', (route) => false);
                  }, color: AppColors.error),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<String> getAddressFromCoordinates(double lat, double lng) async {
    final apiUrl =
        "${ApiService.baseUrl}/geocode?lat=$lat&lng=$lng"; // Put your env variable here later

    final response = await http.get(Uri.parse(apiUrl));

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['address'] ?? "Unknown location";
    } else {
      return "Error fetching location";
    }
  }

  Widget _buildDrawerItem(
    IconData icon,
    String title,
    VoidCallback onTap, {
    Color? color,
  }) {
    return ListTile(
      leading: Icon(icon, color: color ?? AppColors.textPrimary),
      title: Text(
        title,
        style: TextStyle(
          color: color ?? AppColors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }
}

class ServiceType {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final String description;

  ServiceType({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.description,
  });
}
