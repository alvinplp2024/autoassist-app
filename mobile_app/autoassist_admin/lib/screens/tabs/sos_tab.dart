import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../constants/colors.dart';
import 'package:intl/intl.dart';

class SOSTab extends StatefulWidget {
  const SOSTab({Key? key}) : super(key: key);

  @override
  State<SOSTab> createState() => _SOSTabState();
}

class _SOSTabState extends State<SOSTab> {
  bool _loading = true;
  String? _error;
  List<dynamic> _alerts = [];

  @override
  void initState() {
    super.initState();
    _loadSOSAlerts();
  }

  // --- API CALLS ---

  Future<void> _loadSOSAlerts() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await StorageService.getToken();
      if (token == null) {
        throw Exception('Authentication token not found.');
      }

      final result = await ApiService.getSOSAlerts(token: token);

      if (!mounted) return;

      if (result['success']) {
        setState(() {
          _alerts = result['data'] ?? [];
          _loading = false;
        });
      } else {
        setState(() {
          _error = result['message'] ?? 'Failed to load SOS alerts.';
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

  // NOTE: You will need to add the backend endpoint for 'resolveSOSAlert' in a future step
  // and implement a similar toggle function here. For now, we only load them.

  // --- HELPER & WIDGET BUILDERS ---

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'unresolved':
        return AppColors.error;
      case 'in_progress':
        return AppColors.warning;
      case 'resolved':
        return AppColors.success;
      case 'false_alarm':
        return AppColors.textSecondary;
      default:
        return AppColors.textPrimary;
    }
  }

  Widget _buildSOSCard(Map<String, dynamic> alert) {
    final statusColor = _getStatusColor(alert['status'] ?? 'unresolved');

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: statusColor.withOpacity(0.1),
          child: Icon(Icons.warning_amber_rounded, color: statusColor),
        ),
        title: Text(
          'Alert from: ${alert['user_name'] ?? 'Unknown User'} (${alert['user_type']})',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reason: ${alert['reason']?.toUpperCase() ?? 'N/A'}',
              style: const TextStyle(fontSize: 13),
            ),
            Text(
              'Status: ${alert['status']?.toUpperCase() ?? 'N/A'}',
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            Text(
              'Request ID: ${alert['request_id']?.substring(0, 8) ?? 'None'}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              'Time: ${DateFormat('h:mm a, MMM d').format(DateTime.parse(alert['alerted_at']))}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              'Location: ${alert['latitude']}, ${alert['longitude']}',
              style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ],
        ),
        trailing: alert['status'] == 'unresolved'
            ? IconButton(
                icon: const Icon(Icons.call_end, color: AppColors.error),
                // This would trigger a dialog/action to mark as 'resolved' or 'in_progress'
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Action handler (Resolve/Assign) TBD.'),
                    ),
                  );
                },
              )
            : null,
        onTap: () {
          // Future: Navigate to a map view or the associated service request details
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SOS & Incident Alerts'),
        backgroundColor: AppColors.error,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadSOSAlerts,
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.error),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Text(
                  'Error loading alerts: $_error',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _alerts.isEmpty
          ? const Center(child: Text('No active SOS alerts.'))
          : ListView.builder(
              itemCount: _alerts.length,
              itemBuilder: (context, index) {
                return _buildSOSCard(_alerts[index]);
              },
            ),
    );
  }
}
