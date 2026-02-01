import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../constants/colors.dart';

class DashboardTab extends StatefulWidget {
  const DashboardTab({Key? key}) : super(key: key);

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _stats = {};

  @override
  void initState() {
    super.initState();
    _loadDashboardStats();
  }

  // --- API CALLS ---

  Future<void> _loadDashboardStats() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await StorageService.getToken();
      if (token == null) {
        throw Exception('Authentication token not found.');
      }

      final result = await ApiService.getDashboardStats(token: token);

      if (!mounted) return;

      if (result['success']) {
        setState(() {
          // The data structure returns the map of all stats directly
          _stats = result['data'] ?? {};
          _loading = false;
        });
      } else {
        setState(() {
          _error = result['message'] ?? 'Failed to load dashboard statistics.';
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Network Error: $e';
        _loading = false;
      });
    }
  }

  // --- WIDGET BUILDERS ---

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 30),
                Flexible(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Format currency value
  String _formatCurrency(double amount) {
    final formatter = NumberFormat.currency(locale: 'en_US', symbol: '\$');
    return formatter.format(amount);
  }

  @override
  Widget build(BuildContext context) {
    // Safely get stats with default values
    final totalUsers = _stats['total_users']?.toString() ?? '...';
    final totalProviders = _stats['total_providers']?.toString() ?? '...';
    final approvedProviders = _stats['approved_providers']?.toString() ?? '...';
    final totalRequests = _stats['total_requests']?.toString() ?? '...';
    final completedRequests = _stats['completed_requests']?.toString() ?? '...';
    final unresolvedSos = _stats['unresolved_sos_alerts']?.toString() ?? '...';
    final totalRevenue = _formatCurrency(
      _stats['total_revenue']?.toDouble() ?? 0.00,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard Overview'),
        backgroundColor: AppColors.primary,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboardStats,
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Text(
                  'Error loading dashboard: $_error',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Financial Overview ---
                  _buildStatCard(
                    title: 'Total Revenue',
                    value: totalRevenue,
                    icon: Icons.monetization_on,
                    color: AppColors.success,
                  ),
                  const SizedBox(height: 16),

                  // --- Key Alerts ---
                  _buildStatCard(
                    title: 'Unresolved SOS Alerts',
                    value: unresolvedSos,
                    icon: Icons.error,
                    color: AppColors.error,
                  ),
                  const SizedBox(height: 24),

                  const Text(
                    'User & Network Metrics',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const Divider(),

                  // --- User Metrics ---
                  GridView.count(
                    shrinkWrap: true,
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildStatCard(
                        title: 'Total Users',
                        value: totalUsers,
                        icon: Icons.people,
                        color: AppColors.textPrimary,
                      ),
                      _buildStatCard(
                        title: 'Total Providers',
                        value: totalProviders,
                        icon: Icons.two_wheeler,
                        color: AppColors.primary,
                      ),
                      _buildStatCard(
                        title: 'Approved Providers',
                        value: approvedProviders,
                        icon: Icons.verified,
                        color: AppColors.success,
                      ),
                      _buildStatCard(
                        title: 'Total Drivers',
                        value: _stats['total_drivers']?.toString() ?? '...',
                        icon: Icons.drive_eta,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  const Text(
                    'Service Metrics',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const Divider(),

                  // --- Service Metrics ---
                  GridView.count(
                    shrinkWrap: true,
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildStatCard(
                        title: 'Total Requests',
                        value: totalRequests,
                        icon: Icons.list_alt,
                        color: AppColors.warning,
                      ),
                      _buildStatCard(
                        title: 'Completed Jobs',
                        value: completedRequests,
                        icon: Icons.check_circle,
                        color: AppColors.success,
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
