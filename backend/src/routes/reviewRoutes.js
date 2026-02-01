const express = require('express');
const router = express.Router();
const db = require('../config/db');
const { protect, isDriver } = require('../middleware/authMiddleware');

/**
 * @desc    Submit or update a review for a completed request
 * @route   POST /api/reviews
 * @access  Private (Driver)
 */
router.post('/', protect, isDriver, async (req, res) => {
  const { request_id, rating, comment } = req.body;
  const reviewer_id = req.user.id;

  try {
    // Find the provider for the request
    const { rows } = await db.query(
      'SELECT provider_id FROM service_requests WHERE id=$1',
      [request_id]
    );

    if (!rows.length) {
      return res.status(404).json({ message: 'Request not found' });
    }

    const reviewee_id = rows[0].provider_id;

    // Upsert (insert or update) the review
    await db.query(
      `
      INSERT INTO reviews (request_id, reviewer_id, reviewee_id, rating, comment)
      VALUES ($1, $2, $3, $4, $5)
      ON CONFLICT (request_id, reviewer_id)
      DO UPDATE SET rating=$4, comment=$5, created_at=NOW()
      `,
      [request_id, reviewer_id, reviewee_id, rating, comment]
    );

    res.status(201).json({ success: true, message: 'Review saved successfully' });
  } catch (error) {
    console.error('❌ Error saving review:', error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});

module.exports = router;
