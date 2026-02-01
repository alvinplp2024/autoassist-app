const express = require('express');
const router = express.Router();
const db = require('../config/db'); // use require, not import
const { protect, isDriver } = require('../middleware/authMiddleware');
const enhancedDriverController = require('../controllers/enhancedDriverController');

/**
 * @desc    Get all completed or cancelled service requests for a driver
 * @route   GET /api/driver/history
 * @access  Private (Driver)
 */
router.get('/history', protect, isDriver, async (req, res) => {
  try {
    const driverId = req.user.id;

    const query = `
      SELECT 
        sr.id AS request_id,
        sr.service_type,
        sr.status,
        sr.pickup_address,
        sr.final_price,
        sr.requested_at,
        sr.completed_at,
        u.full_name AS provider_name,
        p.amount AS paid_amount,
        r.rating,
        r.comment
      FROM service_requests sr
      LEFT JOIN users u ON sr.provider_id = u.id
      LEFT JOIN payments p ON sr.id = p.request_id
      LEFT JOIN reviews r ON sr.id = r.request_id AND r.reviewer_id = $1
      WHERE sr.driver_id = $1
      ORDER BY sr.requested_at DESC;
    `;

    const { rows } = await db.query(query, [driverId]);
    res.json({ success: true, history: rows });
  } catch (error) {
    console.error('❌ Error fetching driver history:', error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});



router.post("/", protect, isDriver, async (req, res) => {
  const { license_number, vehicle_make, vehicle_model, vehicle_year, vehicle_plate } = req.body;
  const user_id = req.user.id;

  try {
    const { rows } = await db.query(
      "INSERT INTO driver_profiles (user_id, license_number, vehicle_make, vehicle_model, vehicle_year, vehicle_plate) VALUES ($1,$2,$3,$4,$5,$6) RETURNING *",
      [user_id, license_number, vehicle_make, vehicle_model, vehicle_year, vehicle_plate]
    );

    res.json({ success: true, profile: rows[0], message: "Profile created successfully" });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: "Server error" });
  }
});



router.get("/me", protect, isDriver, async (req, res) => {
  try {
    const { rows } = await db.query(
      "SELECT * FROM driver_profiles WHERE user_id = $1",
      [req.user.id]
    );

    if (rows.length === 0) {
      return res.json({ success: true, hasProfile: false });
    }

    res.json({ success: true, hasProfile: true, profile: rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ success: false, message: "Server error" });
  }
});


router.get('/active', protect, isDriver, async (req, res) => {
  try {
    const driverId = req.user.id;

    const query = `
      SELECT 
        sr.id AS request_id,
        sr.service_type,
        sr.status,
        sr.pickup_address,
        sr.final_price,
        sr.requested_at,
        u.full_name AS provider_name,
        pp.business_name
      FROM service_requests sr
      LEFT JOIN users u ON sr.provider_id = u.id
      LEFT JOIN provider_profiles pp ON sr.provider_id = pp.user_id
      WHERE sr.driver_id = $1 
      AND sr.status IN ('pending', 'accepted', 'in_progress', 'awaiting_driver_confirmation')
      ORDER BY sr.requested_at ASC;
    `;

    const { rows } = await db.query(query, [driverId]);
    res.json({ success: true, activeRequests: rows });
  } catch (error) {
    console.error('❌ Error fetching active requests:', error);
    res.status(500).json({ success: false, message: 'Server error' });
  }
});



// Enhanced driver routes
router.get('/nearby-providers', protect, isDriver, enhancedDriverController.getNearbyProviders);
router.get('/stats', protect, isDriver, enhancedDriverController.getDriverStats);
router.get('/wallet', protect, isDriver, enhancedDriverController.getWalletData);

module.exports = router;
