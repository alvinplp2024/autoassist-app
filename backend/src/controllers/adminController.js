const db = require('../config/db');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');

// @desc    Admin login (using phone or email)
// @route   POST /api/auth/login
// @access  Public
// @desc      Admin login (using phone or email)
// @route     POST /api/admin/login
// @access    Public
exports.loginAdmin = async (req, res) => {
  // The client sends 'phone_or_email' (as per ApiService.dart) and 'password'
  const { phone_or_email, password } = req.body; 

  try {
    // 1. Find user by email OR phone and ensure they are an 'admin' user_type
    const result = await db.query(
      'SELECT * FROM users WHERE (email = $1 OR phone = $1) AND user_type = $2', 
      [phone_or_email, 'admin'] // Ensures only admin can log in here
    );
    const user = result.rows[0];

    if (!user) {
      return res.status(401).json({ success: false, message: 'Admin account not found or access denied' });
    }

    // 2. Check password
    const match = await bcrypt.compare(password, user.password_hash);
    if (!match) {
      return res.status(401).json({ success: false, message: 'Invalid password' });
    }

    // 3. Generate JWT token
    const token = jwt.sign({ id: user.id, user_type: user.user_type }, process.env.JWT_SECRET, { expiresIn: '7d' });

    res.json({
      success: true,
      message: 'Admin login successful',
      token,
      data: { // Renamed 'user' to 'data' for consistency with our API service responses
        id: user.id,
        full_name: user.full_name,
        email: user.email,
        phone: user.phone,
        user_type: user.user_type,
      },
    });
  } catch (err) {
    console.error('Admin Login error:', err);
    res.status(500).json({ success: false, message: 'Server error during login' });
  }
};

// --- OBJECTIVE 1: USER & PROVIDER MANAGEMENT ---

// @desc    Get all users (Drivers, Providers, Admins) with provider profile status
// @route   GET /api/admin/users
// @access  Admin
exports.getAllUsers = async (req, res) => {
  try {
    const query = `
      SELECT 
        u.id, u.full_name, u.email, u.phone, u.user_type, u.is_verified, 
        u.created_at, u.profile_photo,
        pp.service_type, pp.is_available, pp.is_approved
      FROM users u
      LEFT JOIN provider_profiles pp ON u.id = pp.user_id
      ORDER BY u.created_at DESC;
    `;
    const result = await db.query(query);

    res.status(200).json({
      success: true,
      message: 'All users fetched successfully',
      data: result.rows,
      total: result.rowCount
    });

  } catch (error) {
    console.error('Get all users error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching users',
      error: error.message
    });
  }
};


// @desc    Approve/Reject a Provider Account
// @route   PUT /api/admin/providers/:id/approve
// @access  Admin
exports.approveProvider = async (req, res) => {
  const { id } = req.params;
  const { is_approved } = req.body; // true or false

  // Sanity check to ensure target user is a provider before updating profile
  const userCheck = await db.query('SELECT user_type FROM users WHERE id = $1', [id]);
  if (userCheck.rowCount === 0 || userCheck.rows[0].user_type !== 'provider') {
    return res.status(404).json({ success: false, message: 'User not found or is not a provider user type' });
  }

  try {
    const result = await db.query(
      `UPDATE provider_profiles 
       SET is_approved = $1, updated_at = NOW() 
       WHERE user_id = $2 
       RETURNING *`,
      [is_approved, id]
    );

    if (result.rowCount === 0) {
      // This means the user exists but their provider_profile row doesn't, which is an error in signup flow.
      return res.status(404).json({ success: false, message: 'Provider profile entry not found. Ensure provider signup is complete.' });
    }

    res.status(200).json({
      success: true,
      message: `Provider ${id} status set to ${is_approved ? 'Approved' : 'Unapproved'}`,
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Approve provider error:', error);
    res.status(500).json({
      success: false,
      message: 'Error updating provider approval status',
      error: error.message
    });
  }
};


// --- OBJECTIVE 2: REQUESTS & ACTIVITY MONITORING ---

// @desc    Get all service requests from the platform
// @route   GET /api/admin/requests
// @access  Admin
exports.getAllRequests = async (req, res) => {
  try {
    // Corrected query: Changed r.assigned_provider_id to r.provider_id
    const query = `
      SELECT 
        r.*, 
        d.full_name AS driver_name,
        p.full_name AS provider_name
      FROM service_requests r
      JOIN users d ON r.driver_id = d.id
      LEFT JOIN users p ON r.provider_id = p.id
      ORDER BY r.requested_at DESC;
    `;
    const result = await db.query(query);

    res.status(200).json({
      success: true,
      message: 'All service requests fetched successfully',
      data: result.rows,
      total: result.rowCount
    });
  } catch (error) {
    console.error('Get all requests error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching requests',
      error: error.message
    });
  }
};


// --- OBJECTIVE 3: SAFETY & CRITICAL INCIDENT MANAGEMENT ---

// @desc      Get all SOS alerts
// @route     GET /api/admin/sos/alerts
// @access    Admin
exports.getSOSAlerts = async (req, res) => {
    try {
        const query = `
            SELECT 
                s.*, 
                u.full_name AS user_name,
                u.user_type,
                a.full_name AS resolved_by_admin_name
            FROM sos_alerts s
            JOIN users u ON s.user_id = u.id
            LEFT JOIN users a ON s.resolved_by_admin_id = a.id
            ORDER BY s.alerted_at DESC;
        `;
        const result = await db.query(query);

        res.status(200).json({
            success: true,
            message: 'SOS alerts fetched successfully',
            data: result.rows,
            total: result.rowCount
        });
    } catch (error) {
        console.error('Get SOS alerts error:', error);
        res.status(500).json({
            success: false,
            message: 'Error fetching SOS alerts',
            error: error.message
        });
    }
};



// --- OBJECTIVE 4: DASHBOARD & ANALYTICS ---

// @desc    Get key dashboard statistics
// @route   GET /api/admin/dashboard/stats
// @access  Admin
exports.getDashboardStats = async (req, res) => {
  try {
    const statsQuery = `
      SELECT
        -- User Counts
        (SELECT COUNT(id) FROM users) AS total_users,
        (SELECT COUNT(id) FROM users WHERE user_type = 'driver') AS total_drivers,
        (SELECT COUNT(id) FROM users WHERE user_type = 'provider') AS total_providers,

        -- Approved Providers Count
        -- Joins users and provider_profiles to count only users who are providers AND approved
        (SELECT COUNT(u.id) FROM users u 
         JOIN provider_profiles pp ON u.id = pp.user_id 
         WHERE u.user_type = 'provider' AND pp.is_approved = TRUE
        ) AS approved_providers,

        -- Request Counts
        (SELECT COUNT(id) FROM service_requests) AS total_requests,
        (SELECT COUNT(id) FROM service_requests WHERE status = 'completed') AS completed_requests,

        -- Financial Stats
        (SELECT COALESCE(SUM(final_price), 0.00) FROM service_requests WHERE status = 'completed') AS total_revenue,

        -- SOS Alerts Count
        (SELECT COUNT(id) FROM sos_alerts WHERE status = 'unresolved') AS unresolved_sos_alerts;
    `;

    const result = await db.query(statsQuery);

    const stats = result.rows[0];

    // Important: PostgreSQL returns aggregate functions (COUNT, SUM) as strings.
    // We must parse them to numbers before sending them to Flutter.
    const formattedStats = {
      total_users: parseInt(stats.total_users, 10),
      total_drivers: parseInt(stats.total_drivers, 10),
      total_providers: parseInt(stats.total_providers, 10),
      approved_providers: parseInt(stats.approved_providers, 10),
      total_requests: parseInt(stats.total_requests, 10),
      completed_requests: parseInt(stats.completed_requests, 10),
      // Use parseFloat for currency (which Flutter expects as a double/number)
      total_revenue: parseFloat(stats.total_revenue), 
      unresolved_sos_alerts: parseInt(stats.unresolved_sos_alerts, 10),
    };


    res.status(200).json({
      success: true,
      message: 'Dashboard stats fetched successfully',
      data: formattedStats,
    });
  } catch (error) {
    console.error('Get dashboard stats error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching dashboard statistics',
      error: error.message
    });
  }
};