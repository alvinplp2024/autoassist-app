import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/storage_service.dart';
import '../../services/location_service.dart';
import '../../services/api_service.dart';
import 'job_history_screen.dart';
import 'track_request_screen.dart';
import 'submit_bid_screen.dart';
import '../../test_location.dart';
import '../../debug_screen.dart';

class ProviderHomeScreen extends StatefulWidget {
  const ProviderHomeScreen({super.key});

  @override
  State<ProviderHomeScreen> createState() => _ProviderHomeScreenState();
}

class _ProviderHomeScreenState extends State<ProviderHomeScreen> {
  Map<String, dynamic>? _userData;
  bool _isLoading = true;
  bool _isOnline = false;
  Position? _currentPosition;
  String _currentAddress = "Getting location...";
  int _activeJobsCount = 0;
  double _todayEarnings = 0.0;
  double _averageRating = 0.0;
  int _totalReviews = 0;
  List<dynamic> _availableRequests = [];
  List<dynamic> _activeJobs = [];
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  void _initializeData() async {
    try {
      print('🔄 Starting data initialization...');
      await _loadUserData();
      await _getCurrentLocation();
      await _loadDashboardData();
      await _loadReviewsData();
      await _loadAvailableRequests();
      await _loadActiveJobs();
      _startPeriodicUpdates();
      print('✅ Data initialization complete');
    } catch (e) {
      print('❌ Error in initialization: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _startPeriodicUpdates() {
    _updateTimer?.cancel();
    if (_isOnline && mounted) {
      _updateTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
        if (_isOnline && mounted) {
          _getCurrentLocation();
          _loadDashboardData(silent: true);
          _loadAvailableRequests();
          _loadActiveJobs();
          _loadReviewsData();
        } else {
          timer.cancel();
        }
      });
    }
  }

  bool get _isApproved => _userData?['is_approved'] == true;

  Future<void> _loadUserData() async {
    try {
      print('👤 Loading user data...');
      final token = await StorageService.getToken();
      if (token == null) {
        print('❌ No token found');
        return;
      }

      print('🔑 Token found, calling API...');
      final profileResult = await ApiService.getProfile(token);
      print('📊 Profile result: $profileResult');
      
      if (profileResult['success'] && mounted) {
        final userData = profileResult['data'];
        print('👤 User data: $userData');
        print('🏢 Service type: ${userData['service_type']}');
        print('✅ Is approved: ${userData['is_approved']}');
        
        setState(() {
          _userData = userData;
          _isOnline = _userData?['is_available'] == true;
          _isLoading = false;
        });
        print('✅ User data loaded successfully');
      } else {
        print('❌ Profile load failed: ${profileResult['message']}');
        if (mounted) {
          setState(() => _isLoading = false);
          _showSnackBar('Profile load failed: ${profileResult['message']}');
        }
      }
    } catch (e) {
      print('❌ Error loading user: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar('Error loading user data: $e');
      }
    }
  }

  Future<void> _loadReviewsData() async {
    try {
      final token = await StorageService.getToken();
      if (token == null) return;

      final reviewsResult = await ApiService.getProviderReviews(token);
      if (reviewsResult['success'] && mounted) {
        setState(() {
          _averageRating = reviewsResult['data']['average_rating'] ?? 0.0;
          _totalReviews = reviewsResult['data']['total_reviews'] ?? 0;
        });
      }
    } catch (e) {
      print('Error loading reviews: $e');
    }
  }

  Future<void> _getCurrentLocation() async {
    try {
      print('📍 Getting current location...');
      final locationData = await LocationService.getCurrentLocationWithAddress();
      
      if (locationData != null && mounted) {
        final position = Position(
          latitude: locationData['latitude'],
          longitude: locationData['longitude'],
          timestamp: DateTime.now(),
          accuracy: locationData['accuracy'] ?? 0.0,
          altitude: 0.0,
          altitudeAccuracy: 0.0,
          heading: 0.0,
          headingAccuracy: 0.0,
          speed: 0.0,
          speedAccuracy: 0.0,
        );
        
        setState(() {
          _currentPosition = position;
          _currentAddress = locationData['address'];
        });
        
        print('✅ Location updated: ${locationData['address']}');

        if (_isOnline) {
          await _updateProviderLocation(position);
        }
      } else {
        print('❌ Failed to get location');
        if (mounted) {
          setState(() => _currentAddress = "Location unavailable");
        }
      }
    } catch (e) {
      print('❌ Location error: $e');
      if (mounted) {
        setState(() => _currentAddress = "Location error: $e");
      }
    }
  }

  Future<void> _updateProviderLocation(Position position) async {
    try {
      final token = await StorageService.getToken();
      if (token != null) {
        await ApiService.updateProviderLocation(
          token: token,
          latitude: position.latitude,
          longitude: position.longitude,
        );
      }
    } catch (e) {
      print('Location update error: $e');
    }
  }

  Future<void> _clearProviderLocation() async {
    try {
      final token = await StorageService.getToken();
      if (token != null) {
        await ApiService.clearProviderLocation(token: token);
      }
    } catch (e) {
      print('Location clear error: $e');
    }
  }

  Future<void> _loadDashboardData({bool silent = false}) async {
    if (!mounted) return;

    try {
      final token = await StorageService.getToken();
      if (token == null) return;

      final earningsRes = await ApiService.getEarnings(token: token);
      if (earningsRes['success'] && mounted) {
        setState(() {
          _todayEarnings = (earningsRes['data']['today'] ?? 0).toDouble();
        });
      }
    } catch (e) {
      print('Dashboard load error: $e');
    }
  }

  Future<void> _loadAvailableRequests() async {
    try {
      print('🔄 Loading available requests...');
      final token = await StorageService.getToken();
      if (token == null) {
        print('❌ No token found');
        return;
      }
      
      print('🔑 Token found, calling getPendingRequests...');
      final requestsResult = await ApiService.getPendingRequests(token: token);
      print('📊 Requests result: $requestsResult');
      
      if (requestsResult['success'] && mounted) {
        final requests = requestsResult['data'] ?? [];
        print('✅ Found ${requests.length} pending requests');
        setState(() {
          _availableRequests = requests;
        });
      } else {
        print('❌ Failed to load requests: ${requestsResult['message']}');
        if (mounted) {
          _showSnackBar('Failed to load requests: ${requestsResult['message']}');
        }
      }
    } catch (e) {
      print('❌ Error loading available requests: $e');
      if (mounted) {
        _showSnackBar('Error loading requests: $e');
      }
    }
  }

  Future<void> _loadActiveJobs() async {
    try {
      final token = await StorageService.getToken();
      if (token == null) return;

      final jobsResult = await ApiService.getActiveJobs(token: token);
      if (jobsResult['success'] && mounted) {
        setState(() {
          _activeJobs = jobsResult['data'] ?? [];
          _activeJobsCount = jobsResult['count'] ?? _activeJobs.length;
        });
      }
    } catch (e) {
      print('Error loading active jobs: $e');
    }
  }

  Future<void> _declineRequest(String requestId) async {
    try {
      final token = await StorageService.getToken();
      if (token == null) return;

      final result = await ApiService.declineRequest(
        token: token,
        requestId: requestId,
      );

      if (result['success']) {
        _showSnackBar('Request declined');
        await _loadAvailableRequests();
      } else {
        _showSnackBar('Failed to decline request: ${result['message']}');
      }
    } catch (e) {
      _showSnackBar('Failed to decline request');
    }
  }

  Future<void> _toggleOnlineStatus() async {
    if (!mounted) return;

    if (!_isOnline && !_isApproved) {
      _showSnackBar('Account pending approval');
      return;
    }

    if (!_isOnline && _currentPosition == null) {
      await _getCurrentLocation();
      if (_currentPosition == null && mounted) {
        _showSnackBar('Enable location to go online');
        return;
      }
    }

    setState(() => _isLoading = true);

    try {
      final token = await StorageService.getToken();
      if (token == null) return;

      final newStatus = !_isOnline;

      if (newStatus) {
        await ApiService.updateAvailability(
          token: token,
          isAvailable: true,
          latitude: _currentPosition!.latitude,
          longitude: _currentPosition!.longitude,
        );
        setState(() => _isOnline = true);
        _startPeriodicUpdates();
        _showSnackBar('You\'re now online!');
      } else {
        await ApiService.updateAvailability(
          token: token,
          isAvailable: false,
          latitude: null,
          longitude: null,
        );
        _updateTimer?.cancel();
        await _clearProviderLocation();
        setState(() => _isOnline = false);
        _showSnackBar('You\'re now offline');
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
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _testApiConnection() async {
    try {
      print('🧪 Testing API connection...');
      final token = await StorageService.getToken();
      if (token == null) {
        _showSnackBar('No token found');
        return;
      }
      
      // Test basic profile endpoint
      final profileResult = await ApiService.getProfile(token);
      print('🧪 Profile test result: $profileResult');
      
      // Test pending requests endpoint
      final requestsResult = await ApiService.getPendingRequests(token: token);
      print('🧪 Requests test result: $requestsResult');
      
      // Show detailed debug info
      String debugInfo = '''API Debug Results:

''';
      debugInfo += '''Profile Success: ${profileResult['success']}
''';
      if (profileResult['success']) {
        final data = profileResult['data'];
        debugInfo += '''Service Type: ${data['service_type']}
''';
        debugInfo += '''Is Approved: ${data['is_approved']}
''';
        debugInfo += '''Is Available: ${data['is_available']}
''';
      }
      
      debugInfo += '''\nRequests Success: ${requestsResult['success']}
''';
      if (requestsResult['success']) {
        debugInfo += '''Request Count: ${requestsResult['count']}
''';
        if (requestsResult['count'] > 0) {
          debugInfo += '''First Request: ${requestsResult['data'][0]['service_type']}
''';
        }
      } else {
        debugInfo += '''Request Error: ${requestsResult['message']}
''';
      }
      
      _showEnterpriseSnackBar(debugInfo);
    } catch (e) {
      print('🧪 API test error: $e');
      _showSnackBar('API test failed: $e');
    }
  }

  void _showEnterpriseSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
          elevation: 8,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF1A1D29),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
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
                  children: [
                    const CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2E7CE4)),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Initializing AutoAssist Pro...',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          _userData?['business_name'] ?? 'AutoAssist Pro',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 20,
          ),
        ),
        backgroundColor: const Color(0xFF1A1D29),
        elevation: 0,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: Icon(
                _isOnline ? Icons.notifications_active : Icons.notifications_off,
                color: _isOnline ? const Color(0xFFFFD700) : Colors.white70,
              ),
              onPressed: () {
                _showEnterpriseSnackBar(
                  _isOnline ? '🔔 Live notifications active' : '🔕 Notifications paused',
                );
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.build, color: Colors.red),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DebugScreen()),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.location_on, color: Colors.white),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LocationTestScreen()),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: IconButton(
              icon: const Icon(Icons.history, color: Colors.white),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const JobHistoryScreen()),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadDashboardData();
          await _loadAvailableRequests();
          await _loadActiveJobs();
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _buildEnterpriseStatusCard(),
              const SizedBox(height: 20),
              _buildEnterpriseStatsGrid(),
              const SizedBox(height: 20),
              _buildEnterpriseAvailableRequests(),
              const SizedBox(height: 20),
              _buildEnterpriseActiveJobs(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEnterpriseStatusCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _isOnline 
            ? [const Color(0xFF10B981), const Color(0xFF059669)]
            : [const Color(0xFF6B7280), const Color(0xFF4B5563)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (_isOnline ? const Color(0xFF10B981) : const Color(0xFF6B7280)).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  _isOnline ? Icons.wifi_tethering : Icons.wifi_off,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isOnline ? 'ONLINE & READY' : 'OFFLINE',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _currentAddress,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              Transform.scale(
                scale: 1.2,
                child: Switch(
                  value: _isOnline,
                  onChanged: (_) => _toggleOnlineStatus(),
                  activeColor: Colors.white,
                  activeTrackColor: Colors.white.withOpacity(0.3),
                ),
              ),
            ],
          ),
          if (!_isApproved) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.pending_actions, color: Colors.white, size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Account pending admin approval',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEnterpriseStatsGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.3,
      children: [
        _buildEnterpriseStatCard(
          'Active Jobs',
          _activeJobsCount.toString(),
          Icons.work_outline,
          const Color(0xFF3B82F6),
          const Color(0xFFDBEAFE),
        ),
        _buildEnterpriseStatCard(
          'Today\'s Earnings',
          'KSh ${_todayEarnings.toStringAsFixed(0)}',
          Icons.trending_up,
          const Color(0xFF10B981),
          const Color(0xFFD1FAE5),
        ),
        _buildEnterpriseStatCard(
          'Rating',
          '${_averageRating.toStringAsFixed(1)} ⭐',
          Icons.star_outline,
          const Color(0xFFF59E0B),
          const Color(0xFFFEF3C7),
        ),
        _buildEnterpriseStatCard(
          'Total Reviews',
          _totalReviews.toString(),
          Icons.rate_review_outlined,
          const Color(0xFF8B5CF6),
          const Color(0xFFEDE9FE),
        ),
      ],
    );
  }

  Widget _buildEnterpriseStatCard(
    String title,
    String value,
    IconData icon,
    Color primaryColor,
    Color backgroundColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: primaryColor, size: 24),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildEnterpriseAvailableRequests() {
    return Container(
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
                  Icons.local_offer,
                  color: Color(0xFF3B82F6),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Service Opportunities',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_availableRequests.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_availableRequests.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  children: [
                    Icon(
                      Icons.search_off,
                      size: 64,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No service requests available',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Service type: ${_userData?['service_type'] ?? 'Not set'}',
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'New opportunities will appear here',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _availableRequests.length,
              itemBuilder: (context, index) {
                final request = _availableRequests[index];
                return _buildEnterpriseRequestCard(request);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildEnterpriseRequestCard(Map<String, dynamic> request) {
    final serviceType = request['service_type']?.toString() ?? 'Unknown';
    final estimatedPrice = request['estimated_price']?.toString() ?? 'TBD';
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF3B82F6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  serviceType.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Est: KSh $estimatedPrice',
                  style: const TextStyle(
                    color: Color(0xFF10B981),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.person, size: 16, color: Color(0xFF6B7280)),
              const SizedBox(width: 8),
              Text(
                request['driver_name'] ?? 'Unknown Driver',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on, size: 16, color: Color(0xFF6B7280)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  request['pickup_address'] ?? 'Location not specified',
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          if (request['description'] != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.note, size: 16, color: Color(0xFF6B7280)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      request['description'],
                      style: const TextStyle(
                        color: Color(0xFF374151),
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SubmitBidScreen(request: request),
                    ),
                  ),
                  icon: const Icon(Icons.local_offer, size: 18),
                  label: const Text('Submit Bid'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3B82F6),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 2,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: () => _declineRequest(request['id']),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFEF4444),
                  side: const BorderSide(color: Color(0xFFEF4444)),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('Pass'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEnterpriseActiveJobs() {
    return Container(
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
                  color: const Color(0xFF10B981).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.work_outline,
                  color: Color(0xFF10B981),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Active Jobs',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_activeJobs.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_activeJobs.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  children: [
                    Icon(
                      Icons.work_off_outlined,
                      size: 64,
                      color: Colors.grey[300],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No active jobs',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Accepted jobs will appear here',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _activeJobs.length,
              itemBuilder: (context, index) {
                final job = _activeJobs[index];
                return _buildEnterpriseJobCard(job);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildEnterpriseJobCard(Map<String, dynamic> job) {
    final serviceType = job['service_type']?.toString() ?? 'Unknown';
    final status = job['status']?.toString() ?? 'Unknown';
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  serviceType.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _getEnterpriseStatusColor(status),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.person, size: 16, color: Color(0xFF6B7280)),
              const SizedBox(width: 8),
              Text(
                job['driver_name'] ?? 'Unknown Driver',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.location_on, size: 16, color: Color(0xFF6B7280)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  job['pickup_address'] ?? 'Location not specified',
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TrackRequestScreen(job: job),
                ),
              ),
              icon: const Icon(Icons.visibility, size: 18),
              label: const Text('View Job Details'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getEnterpriseStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
        return const Color(0xFF3B82F6);
      case 'in_progress':
        return const Color(0xFFF59E0B);
      case 'completed':
        return const Color(0xFF10B981);
      case 'awaiting_driver_confirmation':
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF6B7280);
    }
  }
}