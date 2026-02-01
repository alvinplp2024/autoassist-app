const db = require('../config/db');

// Get nearby providers for driver
exports.getNearbyProviders = async (req, res) => {
  try {
    const driver_id = req.user.id;

    const result = await db.query(
      `SELECT u.id, u.full_name, 
              pp.business_name, pp.service_type, pp.rating, pp.total_jobs,
              pp.current_latitude, pp.current_longitude, pp.is_available
       FROM provider_profiles pp
       JOIN users u ON pp.user_id = u.id
       WHERE pp.is_available = true AND u.is_active = true
       ORDER BY pp.rating DESC, pp.total_jobs DESC
       LIMIT 20`
    );

    res.status(200).json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (error) {
    console.error('Get nearby providers error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching nearby providers',
      error: error.message
    });
  }
};

// Get driver statistics
exports.getDriverStats = async (req, res) => {
  try {
    const driver_id = req.user.id;

    // Get total requests
    const requestsResult = await db.query(
      'SELECT COUNT(*) as total_requests FROM service_requests WHERE driver_id = $1',
      [driver_id]
    );

    // Get savings from bidding
    const savingsResult = await db.query(
      `SELECT COALESCE(SUM(estimated_price - final_price), 0) as savings
       FROM service_requests sr
       JOIN service_bids sb ON sr.id = sb.request_id
       WHERE sr.driver_id = $1 AND sr.status = 'completed' AND sb.status = 'accepted'`,
      [driver_id]
    );

    // Get average rating given by driver
    const ratingResult = await db.query(
      `SELECT COALESCE(AVG(rating), 0) as avg_rating
       FROM reviews WHERE reviewer_id = $1`,
      [driver_id]
    );

    const stats = {
      total_requests: parseInt(requestsResult.rows[0].total_requests),
      savings: parseFloat(savingsResult.rows[0].savings).toFixed(2),
      rating: parseFloat(ratingResult.rows[0].avg_rating).toFixed(1)
    };

    res.status(200).json({
      success: true,
      data: stats
    });

  } catch (error) {
    console.error('Get driver stats error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching driver statistics',
      error: error.message
    });
  }
};

// Get driver wallet data
exports.getWalletData = async (req, res) => {
  try {
    const driver_id = req.user.id;

    // Mock wallet data - implement actual wallet logic
    const walletData = {
      balance: 125.50,
      monthly_earned: 45.00,
      total_saved: 89.25,
      bidding_savings: 34.75,
      transactions: [
        {
          id: 1,
          type: 'credit',
          amount: 25.00,
          description: 'Refund from cancelled service',
          created_at: new Date().toISOString()
        },
        {
          id: 2,
          type: 'debit',
          amount: 45.00,
          description: 'Payment for mechanic service',
          created_at: new Date(Date.now() - 86400000).toISOString()
        }
      ]
    };

    res.status(200).json({
      success: true,
      data: walletData
    });

  } catch (error) {
    console.error('Get wallet data error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching wallet data',
      error: error.message
    });
  }
};