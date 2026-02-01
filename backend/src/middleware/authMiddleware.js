const jwt = require('jsonwebtoken');
const db = require('../config/db');

// Protect routes - verify JWT token
exports.protect = async (req, res, next) => {
  try {
    let token;

    // Check if token exists in headers
    if (req.headers.authorization && req.headers.authorization.startsWith('Bearer')) {
      token = req.headers.authorization.split(' ')[1];
    }

    if (!token) {
      return res.status(401).json({
        success: false,
        message: 'Not authorized, no token provided'
      });
    }

    // Verify token
    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    // Get user from database
    const result = await db.query(
      'SELECT id, phone, email, full_name, user_type, is_verified, is_active FROM users WHERE id = $1',
      [decoded.id]
    );

    if (result.rows.length === 0) {
      return res.status(401).json({
        success: false,
        message: 'User not found'
      });
    }

    const user = result.rows[0];

    // Check if user is active
    if (!user.is_active) {
      return res.status(403).json({
        success: false,
        message: 'Your account has been deactivated'
      });
    }

    // Attach user to request
    req.user = user;
    
    // Log incoming token (moved to correct placement)
    const authHeader = req.headers.authorization;
    console.log('🔐 Incoming token:', authHeader);

    next();

  } catch (error) {
    console.error('Auth middleware error:', error);
    return res.status(401).json({
      success: false,
      message: 'Not authorized, token failed',
      error: error.message
    });

  }
};

// Check if user is a driver
exports.isDriver = (req, res, next) => {
  if (req.user.user_type !== 'driver') {
    return res.status(403).json({
      success: false,
      message: 'Access denied. Drivers only.'
    });
  }
  next();
};

// Check if user is a provider
exports.isProvider = (req, res, next) => {
  if (req.user.user_type !== 'provider') {
    return res.status(403).json({
      success: false,
      message: 'Access denied. Providers only.'
    });
  }
  next();
};

// NEW: Check if user is an approved provider (Critical for going online)
exports.isApprovedProvider = async (req, res, next) => {
  // Ensure they are a provider first
  if (req.user.user_type !== 'provider') {
    return res.status(403).json({
      success: false,
      message: 'Access denied. Must be a provider.'
    });
  }
  
  try {
    const result = await db.query(
      'SELECT is_approved FROM provider_profiles WHERE user_id = $1',
      [req.user.id]
    );

    if (result.rows.length === 0 || result.rows[0].is_approved === false) {
      return res.status(403).json({
        success: false,
        message: 'Your provider account is pending approval by the admin or has been rejected.'
      });
    }
    next();
  } catch (error) {
    console.error('isApprovedProvider check error:', error);
    return res.status(500).json({
      success: false,
      message: 'Server error during provider approval check.'
    });
  }
};

// Check if user is admin
exports.isAdmin = (req, res, next) => {
  if (req.user.user_type !== 'admin') {
    return res.status(403).json({
      success: false,
      message: 'Access denied. Admins only.'
    });
  }
  next();
};