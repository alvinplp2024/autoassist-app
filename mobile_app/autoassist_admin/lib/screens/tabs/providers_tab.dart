import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../constants/colors.dart';
import 'package:intl/intl.dart';

class ProvidersTab extends StatefulWidget {
  const ProvidersTab({Key? key}) : super(key: key);

  @override
  State<ProvidersTab> createState() => _ProvidersTabState();
}

class _ProvidersTabState extends State<ProvidersTab> {
  bool _loading = true;
  String? _error;
  List<dynamic> _users = [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  // --- API CALLS ---

  Future<void> _loadUsers() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await StorageService.getToken();
      if (token == null) {
        throw Exception('Authentication token not found.');
      }

      final result = await ApiService.getAllUsers(token: token);

      if (!mounted) return;

      if (result['success']) {
        // Filter the list to only show Providers for this tab
        final providers = List<dynamic>.from(
          result['data'],
        ).where((user) => user['user_type'] == 'provider').toList();

        setState(() {
          _users = providers;
          _loading = false;
        });
      } else {
        setState(() {
          _error = result['message'] ?? 'Failed to load users.';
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

  Future<void> _toggleApprovalStatus(String userId, bool currentStatus) async {
    final newStatus = !currentStatus;

    // Optimistic UI update
    final index = _users.indexWhere((u) => u['id'] == userId);
    if (index != -1) {
      setState(() {
        _users[index]['is_approved'] = newStatus;
      });
    }

    try {
      final token = await StorageService.getToken();
      if (token == null) throw Exception('Token missing');

      final result = await ApiService.updateProviderApproval(
        token: token,
        userId: userId,
        isApproved: newStatus,
      );

      if (!result['success']) {
        // Revert UI change on failure
        if (index != -1) {
          setState(() {
            _users[index]['is_approved'] = currentStatus;
          });
        }
        // Show error to user
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Failed to update approval.'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Provider ${newStatus ? 'Approved' : 'Unapproved'} successfully!',
            ),
            backgroundColor: newStatus ? AppColors.success : AppColors.error,
          ),
        );
      }
    } catch (e) {
      // Revert UI change on network error
      if (index != -1) {
        setState(() {
          _users[index]['is_approved'] = currentStatus;
        });
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  // --- WIDGET BUILDERS ---

  Widget _buildProviderCard(Map<String, dynamic> provider) {
    final isApproved = provider['is_approved'] ?? false;
    final statusColor = isApproved ? AppColors.success : AppColors.warning;
    final statusText = isApproved ? 'Approved' : 'Pending Review';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: statusColor.withOpacity(0.2),
          child: Icon(Icons.two_wheeler, color: statusColor),
        ),
        title: Text(
          provider['full_name'] ?? 'N/A',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Service: ${provider['service_type'] ?? 'Not Set'}'),
            Text('Phone: ${provider['phone'] ?? 'N/A'}'),
            Text(
              'Status: $statusText',
              style: TextStyle(color: statusColor, fontWeight: FontWeight.w600),
            ),
            if (provider['created_at'] != null)
              Text(
                'Joined: ${DateFormat('MMM d, yyyy').format(DateTime.parse(provider['created_at']))}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
        trailing: ElevatedButton(
          onPressed: () => _toggleApprovalStatus(provider['id'], isApproved),
          style: ElevatedButton.styleFrom(
            backgroundColor: isApproved ? AppColors.error : AppColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: Text(
            isApproved ? 'REJECT' : 'APPROVE',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Provider Management'),
        backgroundColor: AppColors.primary,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadUsers),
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
                  'Error loading providers: $_error',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _users.isEmpty
          ? const Center(child: Text('No providers found for review.'))
          : ListView.builder(
              itemCount: _users.length,
              itemBuilder: (context, index) {
                return _buildProviderCard(_users[index]);
              },
            ),
    );
  }
}
