const db = require('../config/db');

// Provider submits a bid for a service request
exports.submitBid = async (req, res) => {
  try {
    const { request_id, estimated_price, estimated_arrival_time, message } = req.body;
    const provider_id = req.user.id;

    // Validate request exists and is pending
    const requestCheck = await db.query(
      'SELECT * FROM service_requests WHERE id = $1 AND status = $2',
      [request_id, 'pending']
    );

    if (requestCheck.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Request not found or no longer available'
      });
    }

    // Check if provider already bid
    const existingBid = await db.query(
      'SELECT id FROM service_bids WHERE request_id = $1 AND provider_id = $2',
      [request_id, provider_id]
    );

    if (existingBid.rows.length > 0) {
      return res.status(400).json({
        success: false,
        message: 'You have already submitted a bid for this request'
      });
    }

    // Create bid
    const result = await db.query(
      `INSERT INTO service_bids 
       (request_id, provider_id, estimated_price, estimated_arrival_time, message, status) 
       VALUES ($1, $2, $3, $4, $5, 'pending') 
       RETURNING *`,
      [request_id, provider_id, estimated_price, estimated_arrival_time, message]
    );

    // Get provider info for notification
    const providerInfo = await db.query(
      `SELECT u.full_name, pp.business_name, pp.rating 
       FROM users u 
       JOIN provider_profiles pp ON u.id = pp.user_id 
       WHERE u.id = $1`,
      [provider_id]
    );

    // Notify driver via socket
    const io = req.app.get('io');
    io.emit('new_bid', {
      request_id,
      driver_id: requestCheck.rows[0].driver_id,
      bid: {
        ...result.rows[0],
        provider_name: providerInfo.rows[0].full_name,
        business_name: providerInfo.rows[0].business_name,
        provider_rating: providerInfo.rows[0].rating
      }
    });

    res.status(201).json({
      success: true,
      message: 'Bid submitted successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Submit bid error:', error);
    res.status(500).json({
      success: false,
      message: 'Error submitting bid',
      error: error.message
    });
  }
};

// Driver accepts a bid
exports.acceptBid = async (req, res) => {
  try {
    const { bid_id } = req.params;
    const driver_id = req.user.id;

    // Get bid details and verify ownership
    const bidResult = await db.query(
      `SELECT sb.*, sr.driver_id, sr.id as request_id
       FROM service_bids sb
       JOIN service_requests sr ON sb.request_id = sr.id
       WHERE sb.id = $1 AND sr.driver_id = $2 AND sb.status = 'pending'`,
      [bid_id, driver_id]
    );

    if (bidResult.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Bid not found or access denied'
      });
    }

    const bid = bidResult.rows[0];

    // Start transaction
    await db.query('BEGIN');

    try {
      // Accept the bid
      await db.query(
        'UPDATE service_bids SET status = $1, accepted_at = NOW() WHERE id = $2',
        ['accepted', bid_id]
      );

      // Reject all other bids for this request
      await db.query(
        'UPDATE service_bids SET status = $1 WHERE request_id = $2 AND id != $3',
        ['rejected', bid.request_id, bid_id]
      );

      // Update service request
      await db.query(
        `UPDATE service_requests 
         SET provider_id = $1, status = 'accepted', accepted_at = NOW(), estimated_price = $2
         WHERE id = $3`,
        [bid.provider_id, bid.estimated_price, bid.request_id]
      );

      await db.query('COMMIT');

      // Notify provider
      const io = req.app.get('io');
      io.emit('bid_accepted', {
        provider_id: bid.provider_id,
        request_id: bid.request_id,
        bid_id: bid_id
      });

      res.status(200).json({
        success: true,
        message: 'Bid accepted successfully'
      });

    } catch (error) {
      await db.query('ROLLBACK');
      throw error;
    }

  } catch (error) {
    console.error('Accept bid error:', error);
    res.status(500).json({
      success: false,
      message: 'Error accepting bid',
      error: error.message
    });
  }
};

// Get bids for a request (driver view)
exports.getBidsForRequest = async (req, res) => {
  try {
    const { request_id } = req.params;
    const driver_id = req.user.id;

    // Verify request ownership
    const requestCheck = await db.query(
      'SELECT id FROM service_requests WHERE id = $1 AND driver_id = $2',
      [request_id, driver_id]
    );

    if (requestCheck.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Request not found or access denied'
      });
    }

    // Get all bids with provider info
    const result = await db.query(
      `SELECT sb.*, 
              u.full_name as provider_name,
              pp.business_name, pp.rating, pp.total_jobs,
              pp.current_latitude, pp.current_longitude
       FROM service_bids sb
       JOIN users u ON sb.provider_id = u.id
       JOIN provider_profiles pp ON u.id = pp.user_id
       WHERE sb.request_id = $1
       ORDER BY sb.created_at ASC`,
      [request_id]
    );

    res.status(200).json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (error) {
    console.error('Get bids error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching bids',
      error: error.message
    });
  }
};