import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';
import '../../constants/colors.dart';
import 'package:intl/intl.dart';

class UsersTab extends StatefulWidget {
  const UsersTab({Key? key}) : super(key: key);

  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> {
  bool _loading = true;
  String? _error;
  List<dynamic> _users = [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  // --- API CALL ---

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

      // Uses the API call that fetches all users and their provider profile info
      final result = await ApiService.getAllUsers(token: token);

      if (!mounted) return;

      if (result['success']) {
        setState(() {
          _users = result['data'] ?? [];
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

  // --- HELPER & WIDGET BUILDERS ---

  Color _getUserTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'driver':
        return AppColors.primary;
      case 'provider':
        return AppColors.warning;
      case 'admin':
        return AppColors.success;
      default:
        return AppColors.textSecondary;
    }
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final userType = user['user_type'] ?? 'unknown';
    final typeColor = _getUserTypeColor(userType);
    final isApproved = user['is_approved'] ?? false;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: typeColor.withOpacity(0.1),
          child: Icon(Icons.person, color: typeColor),
        ),
        title: Text(
          user['full_name'] ?? 'N/A',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Type: ${userType.toUpperCase()}',
              style: TextStyle(color: typeColor, fontWeight: FontWeight.w600),
            ),
            Text('Email: ${user['email'] ?? 'N/A'}'),
            if (userType == 'provider')
              Text('Service: ${user['service_type'] ?? 'N/A'}'),
            if (userType == 'provider')
              Text(
                'Approval: ${isApproved ? 'APPROVED' : 'PENDING'}',
                style: TextStyle(
                  color: isApproved ? AppColors.success : AppColors.error,
                  fontSize: 12,
                ),
              ),
            if (user['created_at'] != null)
              Text(
                'Joined: ${DateFormat('MMM d, yyyy').format(DateTime.parse(user['created_at']))}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.search, size: 20),
          onPressed: () {
            // Future: Navigate to a detailed screen for this user
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All Users Overview'),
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
                  'Error loading users: $_error',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _users.isEmpty
          ? const Center(
              child: Text('No users found in the system (other than you).'),
            )
          : ListView.builder(
              itemCount: _users.length,
              itemBuilder: (context, index) {
                return _buildUserCard(_users[index]);
              },
            ),
    );
  }
}
