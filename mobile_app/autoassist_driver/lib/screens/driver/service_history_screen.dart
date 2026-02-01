import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import '../../constants/colors.dart';
import '../../services/storage_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'bidding_screen.dart';
import '../../services/location_service.dart';

class ServiceHistoryScreen extends StatefulWidget {
  const ServiceHistoryScreen({super.key});

  @override
  State<ServiceHistoryScreen> createState() => _ServiceHistoryScreenState();
}

class _ServiceHistoryScreenState extends State<ServiceHistoryScreen> {
  bool _isLoading = true;
  List<dynamic> _history = [];
  final String baseUrl = dotenv.env['API_BASE_URL'] ?? 'http://localhost:5000';

  @override
  void initState() {
    super.initState();
    _fetchServiceHistory();
  }

  Future<void> _fetchServiceHistory() async {
    try {
      final token = await StorageService.getToken();
      final response = await http.get(
        Uri.parse('$baseUrl/driver/history'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        List<dynamic> history = data['history'] ?? [];

        // Decode addresses for each history item
        for (var item in history) {
          if (item['pickup_address'] != null) {
            final coords = LocationService.parseCoordinates(
              item['pickup_address'],
            );
            if (coords != null) {
              item['pickup_address'] =
                  await LocationService.getAddressFromCoordinates(
                    coords['lat']!,
                    coords['lng']!,
                  );
            }
          }
        }

        setState(() {
          _history = history;
          _isLoading = false;
        });
      } else {
        throw Exception('Failed to fetch history');
      }
    } catch (e) {
      debugPrint("❌ Error fetching service history: $e");
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to load history')));
      }
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Service History'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      backgroundColor: AppColors.background,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _history.isEmpty
          ? const Center(
              child: Text(
                'No service history yet.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchServiceHistory,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _history.length,
                itemBuilder: (context, index) {
                  final item = _history[index];
                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    margin: const EdgeInsets.only(bottom: 16),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primary.withOpacity(0.1),
                        child: const Icon(
                          Icons.build_circle,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        "${item['service_type']?.toString().toUpperCase() ?? 'SERVICE'}",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item['pickup_address'] != null)
                            Text(
                              item['pickup_address'],
                              style: TextStyle(color: Colors.grey[600]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          const SizedBox(height: 4),
                          Text(
                            item['provider_name'] ?? 'Unknown Provider',
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatDate(item),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            item['final_price'] != null
                                ? "\$${item['final_price']}"
                                : "-",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item['status']?.toString().toUpperCase() ?? '',
                            style: TextStyle(
                              fontSize: 12,
                              color: item['status'] == 'completed'
                                  ? Colors.green
                                  : Colors.red,
                            ),
                          ),
                        ],
                      ),
                      onTap: () => _showOptionsDialog(item),
                    ),
                  );
                },
              ),
            ),
    );
  }

  String _formatDate(Map<String, dynamic> item) {
    try {
      final String? dateStr = item['completed_at'] ?? item['requested_at'];
      if (dateStr == null || dateStr.isEmpty) return '';
      final dt = DateTime.parse(dateStr);
      return DateFormat('MMM d, y • hh:mm a').format(dt);
    } catch (_) {
      return '';
    }
  }

  void _showRatingDialog(Map<String, dynamic> item) {
    double rating = (item['rating'] ?? 0).toDouble();
    final TextEditingController commentCtrl = TextEditingController(
      text: item['comment'] ?? '',
    );

    showDialog(
      context: context,
      builder: (context) {
        double tempRating = rating;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text('Rate ${item['provider_name'] ?? 'Provider'}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('How was your experience?'),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final star = i + 1;
                    return IconButton(
                      icon: Icon(
                        star <= tempRating ? Icons.star : Icons.star_border,
                        color: const Color.fromARGB(255, 1, 164, 96),
                      ),
                      onPressed: () =>
                          setDialogState(() => tempRating = star.toDouble()),
                    );
                  }),
                ),
                TextField(
                  controller: commentCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Leave a comment (optional)',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  await _submitRating(
                    requestId: item['request_id'],
                    rating: tempRating,
                    comment: commentCtrl.text,
                  );
                  if (mounted) Navigator.pop(context);
                  _fetchServiceHistory();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color.fromARGB(255, 1, 164, 96),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Submit'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showDetailsDialog(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Service Details',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _detailRow('Service Type:', item['service_type'] ?? '-'),
              _detailRow('Provider:', item['provider_name'] ?? 'Unknown'),
              _detailRow('Pickup Address:', item['pickup_address'] ?? '-'),
              _detailRow('Status:', item['status'] ?? '-'),
              _detailRow('Completed At:', _formatDate(item)),
              _detailRow(
                'Final Price:',
                item['final_price'] != null ? "\$${item['final_price']}" : '-',
              ),
              const Divider(height: 24),
              if (item['rating'] != null && item['rating'] > 0)
                _detailRow('Your Rating:', '${item['rating']} ⭐'),
              if (item['comment'] != null &&
                  item['comment'].toString().isNotEmpty)
                _detailRow('Your Comment:', item['comment']),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: const TextStyle(color: Colors.black54),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitRating({
    required String requestId,
    required double rating,
    required String comment,
  }) async {
    try {
      final token = await StorageService.getToken();
      final response = await http.post(
        Uri.parse('$baseUrl/reviews'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'request_id': requestId,
          'rating': rating.round(),
          'comment': comment,
        }),
      );

      if (response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Rating submitted successfully')),
          );
        }
      } else {
        throw Exception('Failed to submit rating');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error submitting rating: $e')));
      }
    }
  }

  void _showOptionsDialog(Map<String, dynamic> item) {
    final bool alreadyRated = (item['rating'] != null && item['rating'] > 0);
    final bool isCompleted =
        (item['status']?.toString().toLowerCase() == 'completed');
    final bool isPending =
        (item['status']?.toString().toLowerCase() == 'pending');

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Wrap(
            children: [
              Center(
                child: Container(
                  width: 50,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.info_outline,
                  color: AppColors.primary,
                ),
                title: const Text('View Details'),
                onTap: () {
                  Navigator.pop(context);
                  _showDetailsDialog(item);
                },
              ),
              if (isPending)
                ListTile(
                  leading: const Icon(
                    Icons.local_offer,
                    color: AppColors.primary,
                  ),
                  title: const Text('View Providers'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BiddingScreen(
                          requestId: item['request_id'],
                          serviceType: item['service_type'],
                        ),
                      ),
                    );
                  },
                ),
              if (isCompleted)
                ListTile(
                  leading: Icon(
                    Icons.star_rate_rounded,
                    color: alreadyRated ? Colors.grey : AppColors.primary,
                  ),
                  title: Text(
                    alreadyRated ? 'Already Rated' : 'Rate This Service',
                    style: TextStyle(
                      color: alreadyRated ? Colors.grey : AppColors.textPrimary,
                    ),
                  ),
                  onTap: alreadyRated
                      ? null
                      : () {
                          Navigator.pop(context);
                          _showRatingDialog(item);
                        },
                ),
            ],
          ),
        );
      },
    );
  }
}
