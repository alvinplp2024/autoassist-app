const db = require('../config/db');

// Get today's statistics for provider
exports.getTodayStats = async (req, res) => {
  try {
    const provider_id = req.user.id;
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    // Jobs completed today
    const jobsResult = await db.query(
      `SELECT COUNT(*) as jobs_completed
       FROM service_requests 
       WHERE provider_id = $1 AND status = 'completed' 
       AND completed_at >= $2`,
      [provider_id, today]
    );

    // Earnings today
    const earningsResult = await db.query(
      `SELECT COALESCE(SUM(final_price), 0) as earnings
       FROM service_requests 
       WHERE provider_id = $1 AND status = 'completed' 
       AND completed_at >= $2`,
      [provider_id, today]
    );

    // Bids won today
    const bidsResult = await db.query(
      `SELECT COUNT(*) as bids_won
       FROM service_bids sb
       JOIN service_requests sr ON sb.request_id = sr.id
       WHERE sb.provider_id = $1 AND sb.status = 'accepted' 
       AND sb.accepted_at >= $2`,
      [provider_id, today]
    );

    // Bid win rate
    const totalBidsResult = await db.query(
      `SELECT COUNT(*) as total_bids
       FROM service_bids 
       WHERE provider_id = $1 AND created_at >= $2`,
      [provider_id, today]
    );

    const totalBids = parseInt(totalBidsResult.rows[0].total_bids);
    const bidsWon = parseInt(bidsResult.rows[0].bids_won);
    const bidWinRate = totalBids > 0 ? Math.round((bidsWon / totalBids) * 100) : 0;

    // Average response time
    const responseTimeResult = await db.query(
      `SELECT AVG(EXTRACT(EPOCH FROM (sb.created_at - sr.created_at))/60) as avg_response_time
       FROM service_bids sb
       JOIN service_requests sr ON sb.request_id = sr.id
       WHERE sb.provider_id = $1 AND sb.created_at >= $2`,
      [provider_id, today]
    );

    // Provider rating
    const ratingResult = await db.query(
      `SELECT COALESCE(AVG(rating), 0) as rating
       FROM reviews WHERE reviewee_id = $1`,
      [provider_id]
    );

    const stats = {
      jobs_completed: parseInt(jobsResult.rows[0].jobs_completed),
      earnings: parseFloat(earningsResult.rows[0].earnings).toFixed(2),
      bids_won: bidsWon,
      bid_win_rate: bidWinRate,
      avg_response_time: Math.round(parseFloat(responseTimeResult.rows[0].avg_response_time) || 0),
      rating: parseFloat(ratingResult.rows[0].rating).toFixed(1)
    };

    res.status(200).json({
      success: true,
      data: stats
    });

  } catch (error) {
    console.error('Get today stats error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching today statistics',
      error: error.message
    });
  }
};

// Get comprehensive provider analytics
exports.getProviderAnalytics = async (req, res) => {
  try {
    const provider_id = req.user.id;

    // Earnings data
    const earningsData = await _getEarningsData(provider_id);
    
    // Jobs data
    const jobsData = await _getJobsData(provider_id);
    
    // Rating data
    const ratingData = await _getRatingData(provider_id);
    
    // Bidding data
    const biddingData = await _getBiddingData(provider_id);

    const analytics = {
      earnings: earningsData,
      jobs: jobsData,
      rating: ratingData,
      bidding: biddingData
    };

    res.status(200).json({
      success: true,
      data: analytics
    });

  } catch (error) {
    console.error('Get provider analytics error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching provider analytics',
      error: error.message
    });
  }
};

// Helper function to get earnings data
async function _getEarningsData(provider_id) {
  const totalResult = await db.query(
    `SELECT COALESCE(SUM(final_price), 0) as total
     FROM service_requests 
     WHERE provider_id = $1 AND status = 'completed'`,
    [provider_id]
  );

  const thisMonthResult = await db.query(
    `SELECT COALESCE(SUM(final_price), 0) as this_month
     FROM service_requests 
     WHERE provider_id = $1 AND status = 'completed'
     AND completed_at >= date_trunc('month', CURRENT_DATE)`,
    [provider_id]
  );

  const thisWeekResult = await db.query(
    `SELECT COALESCE(SUM(final_price), 0) as this_week
     FROM service_requests 
     WHERE provider_id = $1 AND status = 'completed'
     AND completed_at >= date_trunc('week', CURRENT_DATE)`,
    [provider_id]
  );

  return {
    total: parseFloat(totalResult.rows[0].total).toFixed(2),
    this_month: parseFloat(thisMonthResult.rows[0].this_month).toFixed(2),
    this_week: parseFloat(thisWeekResult.rows[0].this_week).toFixed(2)
  };
}

// Helper function to get jobs data
async function _getJobsData(provider_id) {
  const totalResult = await db.query(
    'SELECT COUNT(*) as total FROM service_requests WHERE provider_id = $1',
    [provider_id]
  );

  const completedResult = await db.query(
    'SELECT COUNT(*) as completed FROM service_requests WHERE provider_id = $1 AND status = $2',
    [provider_id, 'completed']
  );

  const inProgressResult = await db.query(
    'SELECT COUNT(*) as in_progress FROM service_requests WHERE provider_id = $1 AND status IN ($2, $3)',
    [provider_id, 'accepted', 'in_progress']
  );

  return {
    total: parseInt(totalResult.rows[0].total),
    completed: parseInt(completedResult.rows[0].completed),
    in_progress: parseInt(inProgressResult.rows[0].in_progress)
  };
}

// Helper function to get rating data
async function _getRatingData(provider_id) {
  const avgResult = await db.query(
    'SELECT COALESCE(AVG(rating), 0) as average, COUNT(*) as total_reviews FROM reviews WHERE reviewee_id = $1',
    [provider_id]
  );

  const breakdownResult = await db.query(
    `SELECT rating, COUNT(*) as count 
     FROM reviews 
     WHERE reviewee_id = $1 
     GROUP BY rating 
     ORDER BY rating DESC`,
    [provider_id]
  );

  const breakdown = {};
  breakdownResult.rows.forEach(row => {
    breakdown[row.rating] = parseInt(row.count);
  });

  return {
    average: parseFloat(avgResult.rows[0].average).toFixed(1),
    total_reviews: parseInt(avgResult.rows[0].total_reviews),
    breakdown: breakdown
  };
}

// Helper function to get bidding data
async function _getBiddingData(provider_id) {
  const submittedResult = await db.query(
    'SELECT COUNT(*) as submitted FROM service_bids WHERE provider_id = $1',
    [provider_id]
  );

  const wonResult = await db.query(
    'SELECT COUNT(*) as won FROM service_bids WHERE provider_id = $1 AND status = $2',
    [provider_id, 'accepted']
  );

  const submitted = parseInt(submittedResult.rows[0].submitted);
  const won = parseInt(wonResult.rows[0].won);
  const winRate = submitted > 0 ? Math.round((won / submitted) * 100) : 0;

  return {
    submitted: submitted,
    won: won,
    win_rate: winRate
  };
}