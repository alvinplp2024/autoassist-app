const db = require('../config/db');

// Create a new service request (Driver creates request)
exports.createRequest = async (req, res) => {
  try {
    const {
      service_type,
      pickup_latitude,
      pickup_longitude,
      pickup_address,
      description,
      photo_url
    } = req.body;

    const driver_id = req.user.id;

    // Validate required fields
    if (!service_type || !pickup_latitude || !pickup_longitude) {
      return res.status(400).json({
        success: false,
        message: 'Please provide service type and location'
      });
    }

    // Validate service type
    const validServices = ['mechanic', 'fuel', 'towing', 'tire', 'carwash', 'battery'];
    if (!validServices.includes(service_type)) {
      return res.status(400).json({
        success: false,
        message: 'Invalid service type'
      });
    }

    // Create service request
    const result = await db.query(
      `INSERT INTO service_requests 
      (driver_id, service_type, pickup_latitude, pickup_longitude, pickup_address, description, photo_url, status) 
      VALUES ($1, $2, $3, $4, $5, $6, $7, 'pending') 
      RETURNING *`,
      [driver_id, service_type, pickup_latitude, pickup_longitude, pickup_address, description, photo_url]
    );

    const request = result.rows[0];

    // Fetch driver info
    const driverResult = await db.query(
      'SELECT full_name FROM users WHERE id = $1',
      [driver_id]
    );
    const driver = driverResult.rows[0];

    // Emit socket event to notify nearby providers
    const io = req.app.get('io');
    io.emit('new_service_request', {
      request_id: request.id,
      service_type: request.service_type,
      driverName: driver?.full_name || "Unknown",
      location: {
        latitude: request.pickup_latitude,
        longitude: request.pickup_longitude
      }
    });

    res.status(201).json({
      success: true,
      message: 'Service request created successfully',
      data: request
    });

  } catch (error) {
    console.error('Create request error:', error);
    res.status(500).json({
      success: false,
      message: 'Error creating service request',
      error: error.message
    });
  }
};

// Get current active request for driver
exports.getCurrentRequest = async (req, res) => {
  try {
    const driver_id = req.user.id;

    const result = await db.query(
      `SELECT sr.*, 
              u.full_name as provider_name, 
              u.phone as provider_phone,
              pp.rating as provider_rating,
              pp.business_name
       FROM service_requests sr
       LEFT JOIN users u ON sr.provider_id = u.id
       LEFT JOIN provider_profiles pp ON u.id = pp.user_id
       WHERE sr.driver_id = $1
       AND sr.status NOT IN ('completed', 'cancelled')
       ORDER BY sr.created_at DESC
       LIMIT 1`,
      [driver_id]
    );

    if (result.rows.length === 0) {
      return res.status(200).json({
        success: true,
        data: null,
        message: 'No active request found'
      });
    }

    res.status(200).json({
      success: true,
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Get current request error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching current request',
      error: error.message
    });
  }
};

// Get all requests for logged-in driver
exports.getMyRequests = async (req, res) => {
  try {
    const driver_id = req.user.id;

    const result = await db.query(
      `SELECT sr.*, 
              u.full_name as provider_name, 
              u.phone as provider_phone,
              pp.rating as provider_rating
       FROM service_requests sr
       LEFT JOIN users u ON sr.provider_id = u.id
       LEFT JOIN provider_profiles pp ON u.id = pp.user_id
       WHERE sr.driver_id = $1
       ORDER BY sr.created_at DESC`,
      [driver_id]
    );

    res.status(200).json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (error) {
    console.error('Get requests error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching requests',
      error: error.message
    });
  }
};

// Get single request details
exports.getRequestById = async (req, res) => {
  try {
    const { id } = req.params;
    const user_id = req.user.id;

    const result = await db.query(
      `SELECT sr.*, 
              sr.provider_completed,
              sr.driver_completed,
              d.full_name as driver_name, 
              d.phone as driver_phone,
              p.full_name as provider_name, 
              p.phone as provider_phone,

              -- Calculate average rating from reviews table
              COALESCE((SELECT ROUND(AVG(r.rating)::numeric, 1) 
              FROM reviews r WHERE r.reviewee_id = p.id), 
              0) as provider_rating,
              pp.business_name
       FROM service_requests sr
       LEFT JOIN users d ON sr.driver_id = d.id
       LEFT JOIN users p ON sr.provider_id = p.id
       LEFT JOIN provider_profiles pp ON p.id = pp.user_id
       WHERE sr.id = $1 AND (sr.driver_id = $2 OR sr.provider_id = $2)`,
      [id, user_id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Request not found or access denied'
      });
    }

    res.status(200).json({
      success: true,
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Get request error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching request',
      error: error.message
    });
  }
};

// Find nearby available providers (for matching)
exports.findNearbyProviders = async (req, res) => {
  try {
    const { service_type, latitude, longitude, radius = 10 } = req.query;

    if (!service_type || !latitude || !longitude) {
      return res.status(400).json({
        success: false,
        message: 'Please provide service type and location'
      });
    }

    // Find providers within radius (simplified - using basic distance calculation)
    const result = await db.query(
      `SELECT u.id, u.full_name, u.phone, 
              pp.business_name, pp.service_type, pp.rating, pp.total_jobs,
              pp.current_latitude, pp.current_longitude,
              pp.is_available
       FROM provider_profiles pp
       JOIN users u ON pp.user_id = u.id
       WHERE pp.service_type = $1 
       AND pp.is_available = true
       AND u.is_active = true
       ORDER BY pp.rating DESC
       LIMIT 20`,
      [service_type]
    );

    res.status(200).json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (error) {
    console.error('Find providers error:', error);
    res.status(500).json({
      success: false,
      message: 'Error finding providers',
      error: error.message
    });
  }
};

// Cancel request (Driver only)
exports.cancelRequest = async (req, res) => {
  try {
    const { id } = req.params;
    const driver_id = req.user.id;

    // Check if request exists and belongs to driver
    const checkRequest = await db.query(
      'SELECT * FROM service_requests WHERE id = $1 AND driver_id = $2',
      [id, driver_id]
    );

    if (checkRequest.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Request not found or access denied'
      });
    }

    const request = checkRequest.rows[0];

    // Can only cancel if status is pending or accepted
    if (!['pending', 'accepted'].includes(request.status)) {
      return res.status(400).json({
        success: false,
        message: 'Cannot cancel request in current status'
      });
    }

    // Update request status
    const result = await db.query(
      `UPDATE service_requests 
       SET status = 'cancelled', cancelled_at = NOW() 
       WHERE id = $1 
       RETURNING *`,
      [id]
    );

    // Notify provider via socket
    const io = req.app.get('io');
    if (request.provider_id) {
      io.emit('request_cancelled', {
        request_id: id,
        provider_id: request.provider_id
      });
    }

    res.status(200).json({
      success: true,
      message: 'Request cancelled successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Cancel request error:', error);
    res.status(500).json({
      success: false,
      message: 'Error cancelling request',
      error: error.message
    });
  }
};



// Driver confirms service completion
exports.confirmCompletion = async (req, res) => {
  try {
    const { id } = req.params;
    const driver_id = req.user.id;

    // Ensure driver owns this request
    const check = await db.query(
      'SELECT * FROM service_requests WHERE id = $1 AND driver_id = $2',
      [id, driver_id]
    );

    if (check.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Request not found or access denied'
      });
    }

    const request = check.rows[0];

    // Mark driver as completed, and finalize if provider already did
    const result = await db.query(
      `UPDATE service_requests
       SET driver_completed = TRUE,
           completed_at = CASE 
               WHEN provider_completed = TRUE THEN NOW()
               ELSE completed_at
           END,
           status = CASE
               WHEN provider_completed = TRUE THEN 'completed'
               ELSE status
           END
       WHERE id = $1
       RETURNING *`,
      [id]
    );

    const updated = result.rows[0];

    // Notify provider if both sides completed
    if (updated.status === 'completed') {
      const io = req.app.get('io');
      io.emit('service_fully_completed', {
        request_id: id,
        provider_id: updated.provider_id,
        driver_id: updated.driver_id
      });
    }

    return res.status(200).json({
      success: true,
      message: 'Completion confirmed successfully',
      data: updated
    });
  } catch (error) {
    console.error('Confirm completion error:', error);
    res.status(500).json({
      success: false,
      message: 'Error confirming completion',
      error: error.message
    });
  }
};
