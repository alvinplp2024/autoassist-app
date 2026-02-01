import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../constants/colors.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import 'request_service_screen.dart';
import 'active_requests_screen.dart';
import 'driver_wallet_screen.dart';

class EnhancedDriverHomeScreen extends StatefulWidget {
  const EnhancedDriverHomeScreen({super.key});

  @override
  State<EnhancedDriverHomeScreen> createState() => _EnhancedDriverHomeScreenState();
}

class _EnhancedDriverHomeScreenState extends State<EnhancedDriverHomeScreen> {
  Map<String, dynamic>? _userData;
  String _currentAddress = "Getting location...";
  List<Map<String, dynamic>> _nearbyProviders = [];
  Map<String, dynamic> _driverStats = {};

  final List<ServiceType> _services = [
    ServiceType(id: 'mechanic', name: 'Mechanic', icon: Icons.build_circle, color: AppColors.mechanic),
    ServiceType(id: 'fuel', name: 'Fuel', icon: Icons.local_gas_station, color: AppColors.fuel),
    ServiceType(id: 'towing', name: 'Towing', icon: Icons.local_shipping, color: AppColors.towing),
    ServiceType(id: 'tire', name: 'Tire', icon: Icons.album, color: AppColors.tire),
    ServiceType(id: 'carwash', name: 'Car Wash', icon: Icons.water_drop, color: AppColors.carwash),
    ServiceType(id: 'battery', name: 'Battery', icon: Icons.battery_charging_full, color: AppColors.battery),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadUserData(),
      _getCurrentLocation(),
      _loadNearbyProviders(),
      _loadDriverStats(),
    ]);
  }

  Future<void> _loadUserData() async {
    final user = await StorageService.getUser();
    setState(() => _userData = user);
  }

  Future<void> _getCurrentLocation() async {
    try {
      await Geolocator.getCurrentPosition();
      // Get address from coordinates
      setState(() => _currentAddress = "Current Location");
    } catch (e) {
      setState(() => _currentAddress = "Location unavailable");
    }
  }

  Future<void> _loadNearbyProviders() async {
    try {
      final token = await StorageService.getToken();
      final response = await ApiService.getNearbyProviders(token: token!);
      if (response['success']) {
        setState(() => _nearbyProviders = List<Map<String, dynamic>>.from(response['data']));
      }
    } catch (e) {
      print('Error loading providers: $e');
    }
  }

  Future<void> _loadDriverStats() async {
    try {
      final token = await StorageService.getToken();
      final response = await ApiService.getDriverStats(token: token!);
      if (response['success']) {
        setState(() => _driverStats = response['data']);
      }
    } catch (e) {
      print('Error loading stats: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadData,
          child: CustomScrollView(
            slivers: [
              _buildAppBar(),
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    _buildQuickActions(),
                    const SizedBox(height: 20),
                    _buildLocationCard(),
                    const SizedBox(height: 20),
                    _buildStatsCards(),
                    const SizedBox(height: 20),
                    _buildServicesGrid(),
                    const SizedBox(height: 20),
                    _buildNearbyProviders(),
                    const SizedBox(height: 20),
                    _buildRecentActivity(),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _buildSOSButton(),
    );
  }

  SliverAppBar _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 120,
      floating: false,
      pinned: true,
      backgroundColor: AppColors.primary,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Hello, ${_userData?['full_name']?.split(' ')[0] ?? 'Driver'}!',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text(
                    'What service do you need today?',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.notifications_outlined, color: Colors.white),
          onPressed: () {},
        ),
        IconButton(
          icon: const Icon(Icons.account_circle, color: Colors.white),
          onPressed: () {},
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildQuickActionCard(
              'Active Requests',
              Icons.pending_actions,
              AppColors.warning,
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ActiveRequestsScreen())),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildQuickActionCard(
              'Wallet',
              Icons.account_balance_wallet,
              AppColors.success,
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DriverWalletScreen())),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionCard(String title, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.location_on, color: AppColors.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Current Location', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Text(_currentAddress, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.my_location, color: AppColors.primary),
            onPressed: _getCurrentLocation,
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCards() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(child: _buildStatCard('Total Requests', '${_driverStats['total_requests'] ?? 0}', Icons.receipt_long, AppColors.info)),
          const SizedBox(width: 12),
          Expanded(child: _buildStatCard('Saved Money', '\$${_driverStats['savings'] ?? '0.00'}', Icons.savings, AppColors.success)),
          const SizedBox(width: 12),
          Expanded(child: _buildStatCard('Avg Rating', '${_driverStats['rating'] ?? '0.0'}', Icons.star, AppColors.accent)),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          Text(title, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildServicesGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text('Select Service', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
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
              childAspectRatio: 0.9,
            ),
            itemCount: _services.length,
            itemBuilder: (context, index) => _buildServiceCard(_services[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildServiceCard(ServiceType service) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RequestServiceScreen(
            serviceType: service.id,
            serviceName: service.name,
            serviceColor: service.color,
            address: _currentAddress,
          ),
        ),
      ),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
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
            Text(service.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildNearbyProviders() {
    if (_nearbyProviders.isEmpty) return const SizedBox();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text('Nearby Providers', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 120,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: _nearbyProviders.length,
            itemBuilder: (context, index) {
              final provider = _nearbyProviders[index];
              return Container(
                width: 200,
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(provider['business_name'] ?? 'Provider', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(provider['service_type'], style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.star, size: 14, color: AppColors.accent),
                        Text(' ${provider['rating'] ?? '0.0'}', style: const TextStyle(fontSize: 12)),
                        const Spacer(),
                        Text('${provider['distance'] ?? '0.0'} km', style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRecentActivity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Recent Activity', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              TextButton(onPressed: () {}, child: const Text('View All')),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)],
          ),
          child: const Center(
            child: Text('No recent activity', style: TextStyle(color: AppColors.textSecondary)),
          ),
        ),
      ],
    );
  }

  Widget _buildSOSButton() {
    return FloatingActionButton.extended(
      onPressed: () {},
      backgroundColor: AppColors.error,
      icon: const Icon(Icons.sos, size: 24),
      label: const Text('SOS', style: TextStyle(fontWeight: FontWeight.bold)),
    );
  }
}

class ServiceType {
  final String id, name;
  final IconData icon;
  final Color color;
  ServiceType({required this.id, required this.name, required this.icon, required this.color});
}