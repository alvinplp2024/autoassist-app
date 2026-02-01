const express = require('express');
const router = express.Router();
const db = require('../config/db');
const { protect, isProvider, isDriver } = require('../middleware/authMiddleware');

// Submit bid (doesn't accept request, just creates bid)
router.post('/submit', protect, isProvider, async (req, res) => {
  try {
    const { request_id, estimated_price, estimated_arrival_time, message } = req.body;
    const provider_id = req.user.id;

    // Check if request exists and is pending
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

    // Create bids table if not exists
    await db.query(`
      CREATE TABLE IF NOT EXISTS bids (
        id SERIAL PRIMARY KEY,
        request_id INTEGER REFERENCES service_requests(id),
        provider_id INTEGER REFERENCES users(id),
        estimated_price DECIMAL(10,2),
        estimated_arrival_time INTEGER,
        message TEXT,
        status VARCHAR(20) DEFAULT 'pending',
        created_at TIMESTAMP DEFAULT NOW()
      )
    `);

    // Insert bid
    const result = await db.query(
      `INSERT INTO bids (request_id, provider_id, estimated_price, estimated_arrival_time, message)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [request_id, provider_id, estimated_price, estimated_arrival_time, message]
    );

    res.status(200).json({
      success: true,
      message: 'Bid submitted successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Submit bid error:', error);
    res.status(500).json({
      success: false,
      message: 'Error submitting bid'
    });
  }
});

// Get bids for a request (for driver to see)
router.get('/request/:request_id', protect, isDriver, async (req, res) => {
  try {
    const { request_id } = req.params;

    const result = await db.query(`
      SELECT b.*, u.full_name, pp.business_name, pp.rating
      FROM bids b
      JOIN users u ON b.provider_id = u.id
      LEFT JOIN provider_profiles pp ON b.provider_id = pp.user_id
      WHERE b.request_id = $1 AND b.status = 'pending'
      ORDER BY b.estimated_price ASC
    `, [request_id]);

    res.json({
      success: true,
      data: result.rows
    });

  } catch (error) {
    console.error('Get bids error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching bids'
    });
  }
});

// Accept bid (driver chooses provider)
router.post('/accept/:bid_id', protect, isDriver, async (req, res) => {
  try {
    const { bid_id } = req.params;

    // Get bid details
    const bidResult = await db.query(
      'SELECT * FROM bids WHERE id = $1',
      [bid_id]
    );

    if (bidResult.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Bid not found'
      });
    }

    const bid = bidResult.rows[0];

    // Accept the request
    await db.query(
      `UPDATE service_requests 
       SET provider_id = $1, status = 'accepted', final_price = $2, accepted_at = NOW()
       WHERE id = $3`,
      [bid.provider_id, bid.estimated_price, bid.request_id]
    );

    // Mark bid as accepted, others as rejected
    await db.query(
      'UPDATE bids SET status = $1 WHERE id = $2',
      ['accepted', bid_id]
    );

    await db.query(
      'UPDATE bids SET status = $1 WHERE request_id = $2 AND id != $3',
      ['rejected', bid.request_id, bid_id]
    );

    res.json({
      success: true,
      message: 'Bid accepted successfully'
    });

  } catch (error) {
    console.error('Accept bid error:', error);
    res.status(500).json({
      success: false,
      message: 'Error accepting bid'
    });
  }
});

module.exports = router;