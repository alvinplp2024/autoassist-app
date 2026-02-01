import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../constants/colors.dart';
import 'package:intl/intl.dart';

class RequestsTab extends StatefulWidget {
  const RequestsTab({Key? key}) : super(key: key);

  @override
  State<RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<RequestsTab> {
  bool _loading = true;
  String? _error;
  List<dynamic> _requests = [];

  @override
  void initState() {
    super.initState();
    _loadAllRequests();
  }

  // --- API CALLS ---

  Future<void> _loadAllRequests() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await StorageService.getToken();
      if (token == null) {
        throw Exception('Authentication token not found.');
      }

      final result = await ApiService.getAllRequests(token: token);

      if (!mounted) return;

      if (result['success']) {
        setState(() {
          _requests = result['data'] ?? [];
          _loading = false;
        });
      } else {
        setState(() {
          _error = result['message'] ?? 'Failed to load requests.';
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

  // --- HELPER & WIDGET BUILDERS ---

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return AppColors.warning;
      case 'accepted':
      case 'in_progress':
        return AppColors.primary;
      case 'completed':
        return AppColors.success;
      case 'cancelled':
        return AppColors.textSecondary;
      default:
        return AppColors.textPrimary;
    }
  }

  IconData _getServiceIcon(String serviceType) {
    switch (serviceType.toLowerCase()) {
      case 'mechanic':
        return Icons.build;
      case 'fuel':
        return Icons.local_gas_station;
      case 'towing':
        return Icons.local_shipping;
      case 'tire':
        return Icons.tire_repair;
      case 'carwash':
        return Icons.local_car_wash;
      case 'battery':
        return Icons.battery_charging_full;
      default:
        return Icons.help_outline;
    }
  }

  Widget _buildRequestCard(Map<String, dynamic> request) {
    final statusColor = _getStatusColor(request['status'] ?? 'unknown');
    final serviceIcon = _getServiceIcon(request['service_type'] ?? 'unknown');
    final formattedTime = request['requested_at'] != null
        ? DateFormat(
            'h:mm a, MMM d',
          ).format(DateTime.parse(request['requested_at']))
        : 'N/A';

    final providerName = request['provider_name'] != null
        ? request['provider_name']
        : (request['status'] == 'pending' ? 'Unassigned' : 'N/A');

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: statusColor.withOpacity(0.15),
          child: Icon(serviceIcon, color: statusColor),
        ),
        title: Text(
          request['service_type']?.toUpperCase() ?? 'SERVICE REQUEST',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status: ${request['status']?.toUpperCase() ?? 'N/A'}',
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Driver: ${request['driver_name'] ?? 'Unknown'}',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              'Provider: $providerName',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              'Requested: $formattedTime',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          size: 16,
          color: AppColors.textSecondary,
        ),
        onTap: () {
          // Future: Navigate to a detailed screen for this request
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Viewing details for Request ID: ${request['id']?.substring(0, 8)}',
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All Service Requests'),
        backgroundColor: AppColors.primary,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAllRequests,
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
                  'Error loading requests: $_error',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _requests.isEmpty
          ? const Center(child: Text('No service requests found.'))
          : ListView.builder(
              itemCount: _requests.length,
              itemBuilder: (context, index) {
                return _buildRequestCard(_requests[index]);
              },
            ),
    );
  }
}
