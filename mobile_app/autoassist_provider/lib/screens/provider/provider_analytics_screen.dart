import 'package:flutter/material.dart';
import '../../constants/colors.dart';
import '../../services/api_service.dart';
import '../../services/storage_service.dart';

class ProviderAnalyticsScreen extends StatefulWidget {
  const ProviderAnalyticsScreen({super.key});

  @override
  State<ProviderAnalyticsScreen> createState() => _ProviderAnalyticsScreenState();
}

class _ProviderAnalyticsScreenState extends State<ProviderAnalyticsScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic> _analyticsData = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    try {
      final token = await StorageService.getToken();
      final response = await ApiService.getProviderAnalytics(token: token!);
      
      if (response['success']) {
        setState(() {
          _analyticsData = response['data'];
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Analytics'),
        backgroundColor: AppColors.primary,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Bidding'),
            Tab(text: 'Performance'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildOverviewTab(),
                _buildBiddingTab(),
                _buildPerformanceTab(),
              ],
            ),
    );
  }

  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildEarningsCard(),
          const SizedBox(height: 16),
          _buildJobsStatsCard(),
          const SizedBox(height: 16),
          _buildRatingCard(),
          const SizedBox(height: 16),
          _buildMonthlyTrend(),
        ],
      ),
    );
  }

  Widget _buildBiddingTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildBiddingStatsCard(),
          const SizedBox(height: 16),
          _buildBidWinRateCard(),
          const SizedBox(height: 16),
          _buildCompetitiveAnalysis(),
          const SizedBox(height: 16),
          _buildBiddingTips(),
        ],
      ),
    );
  }

  Widget _buildPerformanceTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildResponseTimeCard(),
          const SizedBox(height: 16),
          _buildCustomerSatisfactionCard(),
          const SizedBox(height: 16),
          _buildServiceQualityMetrics(),
          const SizedBox(height: 16),
          _buildImprovementSuggestions(),
        ],
      ),
    );
  }

  Widget _buildEarningsCard() {
    final earnings = _analyticsData['earnings'] ?? {};
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.success, Color(0xFF4CAF50)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.success.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Total Earnings',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            '\$${earnings['total'] ?? '0.00'}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildEarningsInfo('This Month', '\$${earnings['this_month'] ?? '0.00'}'),
              const Spacer(),
              _buildEarningsInfo('This Week', '\$${earnings['this_week'] ?? '0.00'}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEarningsInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildJobsStatsCard() {
    final jobs = _analyticsData['jobs'] ?? {};
    
    return Container(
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
          const Text(
            'Job Statistics',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildStatItem('Total Jobs', '${jobs['total'] ?? 0}', Icons.work, AppColors.info)),
              Expanded(child: _buildStatItem('Completed', '${jobs['completed'] ?? 0}', Icons.check_circle, AppColors.success)),
              Expanded(child: _buildStatItem('In Progress', '${jobs['in_progress'] ?? 0}', Icons.pending, AppColors.warning)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 8),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary), textAlign: TextAlign.center),
      ],
    );
  }

  Widget _buildRatingCard() {
    final rating = _analyticsData['rating'] ?? {};
    
    return Container(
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
      child: Row(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${rating['average'] ?? '0.0'}',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent,
                  ),
                ),
                const Text('⭐', style: TextStyle(fontSize: 16)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Customer Rating', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Based on ${rating['total_reviews'] ?? 0} reviews', 
                     style: const TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                _buildRatingBar(rating['breakdown'] ?? {}),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRatingBar(Map<String, dynamic> breakdown) {
    return Column(
      children: List.generate(5, (index) {
        final star = 5 - index;
        final count = breakdown['$star'] ?? 0;
        final total = breakdown.values.fold(0, (sum, val) => sum + (val as int));
        final percentage = total > 0 ? (count / total) : 0.0;
        
        return Row(
          children: [
            Text('$star', style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 4),
            Expanded(
              child: LinearProgressIndicator(
                value: percentage,
                backgroundColor: Colors.grey.shade200,
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.accent),
              ),
            ),
            const SizedBox(width: 4),
            Text('$count', style: const TextStyle(fontSize: 12)),
          ],
        );
      }),
    );
  }

  Widget _buildBiddingStatsCard() {
    final bidding = _analyticsData['bidding'] ?? {};
    
    return Container(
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
          const Text('Bidding Performance', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildStatItem('Bids Submitted', '${bidding['submitted'] ?? 0}', Icons.send, AppColors.info)),
              Expanded(child: _buildStatItem('Bids Won', '${bidding['won'] ?? 0}', Icons.emoji_events, AppColors.success)),
              Expanded(child: _buildStatItem('Win Rate', '${bidding['win_rate'] ?? 0}%', Icons.trending_up, AppColors.accent)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBidWinRateCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.success.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.trending_up, color: AppColors.success),
              SizedBox(width: 8),
              Text('Bid Win Rate Trend', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Your bid win rate has improved by 15% this month!', 
               style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          const Text('• Competitive pricing strategy is working', style: TextStyle(fontSize: 12)),
          const Text('• Fast response times are appreciated', style: TextStyle(fontSize: 12)),
          const Text('• Customer messages are building trust', style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildCompetitiveAnalysis() {
    return Container(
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
          const Text('Competitive Analysis', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _buildCompetitiveItem('Average Bid Price', '\$45.00', 'Your Average: \$42.00', AppColors.success),
          _buildCompetitiveItem('Response Time', '8 minutes', 'Your Average: 5 minutes', AppColors.success),
          _buildCompetitiveItem('Win Rate', '35%', 'Your Rate: 42%', AppColors.success),
        ],
      ),
    );
  }

  Widget _buildCompetitiveItem(String metric, String market, String yours, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(metric, style: const TextStyle(fontWeight: FontWeight.w500)),
                Text('Market: $market', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          Text(yours, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildBiddingTips() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.info.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.info.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.lightbulb_outline, color: AppColors.info),
              SizedBox(width: 8),
              Text('Bidding Tips', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          const Text('• Respond within 3 minutes for better chances', style: TextStyle(fontSize: 12)),
          const Text('• Price competitively but maintain profit margins', style: TextStyle(fontSize: 12)),
          const Text('• Include personal messages to build trust', style: TextStyle(fontSize: 12)),
          const Text('• Maintain high service quality for better ratings', style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildResponseTimeCard() {
    return Container(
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
          const Text('Response Time', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildStatItem('Average', '5.2 min', Icons.timer, AppColors.info)),
              Expanded(child: _buildStatItem('Best', '1.5 min', Icons.flash_on, AppColors.success)),
              Expanded(child: _buildStatItem('Target', '< 3 min', Icons.flag, AppColors.warning)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerSatisfactionCard() {
    return Container(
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
          const Text('Customer Satisfaction', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildStatItem('Satisfaction', '94%', Icons.sentiment_very_satisfied, AppColors.success)),
              Expanded(child: _buildStatItem('Repeat Customers', '67%', Icons.repeat, AppColors.info)),
              Expanded(child: _buildStatItem('Referrals', '23%', Icons.share, AppColors.accent)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildServiceQualityMetrics() {
    return Container(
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
          const Text('Service Quality Metrics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          _buildQualityMetric('On-time Arrival', 0.92, AppColors.success),
          _buildQualityMetric('Job Completion Rate', 0.98, AppColors.success),
          _buildQualityMetric('Customer Communication', 0.89, AppColors.info),
          _buildQualityMetric('Problem Resolution', 0.95, AppColors.success),
        ],
      ),
    );
  }

  Widget _buildQualityMetric(String label, double value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 14)),
              Text('${(value * 100).toInt()}%', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: value,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ],
      ),
    );
  }

  Widget _buildImprovementSuggestions() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warning.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.trending_up, color: AppColors.warning),
              SizedBox(width: 8),
              Text('Improvement Suggestions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          const Text('• Improve communication response time by 20%', style: TextStyle(fontSize: 12)),
          const Text('• Consider offering package deals for repeat customers', style: TextStyle(fontSize: 12)),
          const Text('• Update your service area to reach more customers', style: TextStyle(fontSize: 12)),
          const Text('• Add more service photos to build trust', style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildMonthlyTrend() {
    return Container(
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
          const Text('Monthly Trend', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Container(
            height: 100,
            child: const Center(
              child: Text('Chart placeholder - Monthly earnings and job trends', 
                   style: TextStyle(color: AppColors.textSecondary)),
            ),
          ),
        ],
      ),
    );
  }
}