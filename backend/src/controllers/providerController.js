const db = require('../config/db');

// Get pending service requests for provider's service type
exports.getPendingRequests = async (req, res) => {
  try {
    const provider_id = req.user.id;

    // Get provider's service type
    const providerInfo = await db.query(
      'SELECT service_type FROM provider_profiles WHERE user_id = $1',
      [provider_id]
    );

    if (providerInfo.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Provider profile not found. Please complete your profile.'
      });
    }

    const service_type = providerInfo.rows[0].service_type;

    // Get all pending requests for this service type
    const result = await db.query(
      `SELECT sr.*, 
              u.full_name as driver_name, 
              u.phone as driver_phone,
              dp.vehicle_make, 
              dp.vehicle_model, 
              dp.vehicle_plate
       FROM service_requests sr
       JOIN users u ON sr.driver_id = u.id
       LEFT JOIN driver_profiles dp ON u.id = dp.user_id
       WHERE sr.service_type = $1 
       AND sr.status = 'pending'
       ORDER BY sr.created_at DESC`,
      [service_type]
    );

    res.status(200).json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (error) {
    console.error('Get pending requests error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching pending requests',
      error: error.message
    });
  }
};

// Accept a service request
exports.acceptRequest = async (req, res) => {
  try {
    const { id } = req.params;
    const provider_id = req.user.id;

    // Check if request exists and is still pending
    const checkRequest = await db.query(
      'SELECT * FROM service_requests WHERE id = $1',
      [id]
    );

    if (checkRequest.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Service request not found'
      });
    }

    const request = checkRequest.rows[0];

    if (request.status !== 'pending') {
      return res.status(400).json({
        success: false,
        message: 'This request has already been accepted or completed'
      });
    }

    // Accept the request
    const result = await db.query(
      `UPDATE service_requests 
       SET provider_id = $1, status = 'accepted', accepted_at = NOW() 
       WHERE id = $2 
       RETURNING *`,
      [provider_id, id]
    );

    // Notify driver via socket
    const io = req.app.get('io');
    io.emit('request_accepted', {
      request_id: id,
      driver_id: request.driver_id,
      provider_id: provider_id
    });

    res.status(200).json({
      success: true,
      message: 'Request accepted successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Accept request error:', error);
    res.status(500).json({
      success: false,
      message: 'Error accepting request',
      error: error.message
    });
  }
};

// Get provider's active jobs
exports.getMyJobs = async (req, res) => {
  try {
    const provider_id = req.user.id;

    const result = await db.query(
      `SELECT sr.*, 
              u.full_name as driver_name, 
              u.phone as driver_phone,
              dp.vehicle_make, 
              dp.vehicle_model, 
              dp.vehicle_plate
       FROM service_requests sr
       JOIN users u ON sr.driver_id = u.id
       LEFT JOIN driver_profiles dp ON u.id = dp.user_id
       WHERE sr.provider_id = $1
       ORDER BY sr.created_at DESC`,
      [provider_id]
    );

    res.status(200).json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (error) {
    console.error('Get jobs error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching jobs',
      error: error.message
    });
  }
};




// Get provider's active jobs only
exports.getActiveJobs = async (req, res) => {
  try {
    const provider_id = req.user.id;

    const result = await db.query(
      `SELECT sr.*, 
              u.full_name as driver_name, 
              u.phone as driver_phone,
              dp.vehicle_make, 
              dp.vehicle_model, 
              dp.vehicle_plate
       FROM service_requests sr
       JOIN users u ON sr.driver_id = u.id
       LEFT JOIN driver_profiles dp ON u.id = dp.user_id
       WHERE sr.provider_id = $1 
       AND sr.status IN ('accepted', 'in_progress', 'awaiting_driver_confirmation')
       ORDER BY sr.created_at DESC`,
      [provider_id]
    );

    res.status(200).json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (error) {
    console.error('Get active jobs error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching active jobs',
      error: error.message
    });
  }
};

// Start service (Provider arrives and starts working)
exports.startService = async (req, res) => {
  try {
    const { id } = req.params;
    const provider_id = req.user.id;

    // Check if request belongs to provider
    const checkRequest = await db.query(
      'SELECT * FROM service_requests WHERE id = $1 AND provider_id = $2',
      [id, provider_id]
    );

    if (checkRequest.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Request not found or access denied'
      });
    }

    const request = checkRequest.rows[0];

    if (request.status !== 'accepted') {
      return res.status(400).json({
        success: false,
        message: 'Cannot start service. Request must be accepted first.'
      });
    }

    // Update status to in_progress
    const result = await db.query(
      `UPDATE service_requests 
       SET status = 'in_progress', started_at = NOW() 
       WHERE id = $1 
       RETURNING *`,
      [id]
    );

    // Notify driver
    const io = req.app.get('io');
    io.emit('service_started', {
      request_id: id,
      driver_id: request.driver_id
    });

    res.status(200).json({
      success: true,
      message: 'Service started successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Start service error:', error);
    res.status(500).json({
      success: false,
      message: 'Error starting service',
      error: error.message
    });
  }
};

// Complete service
exports.completeService = async (req, res) => {
  try {
    const { id } = req.params;
    const { final_price } = req.body;
    const provider_id = req.user.id;

    if (!final_price) {
      return res.status(400).json({
        success: false,
        message: 'Please provide final price'
      });
    }

    // Check if request belongs to provider
    const checkRequest = await db.query(
      'SELECT * FROM service_requests WHERE id = $1 AND provider_id = $2',
      [id, provider_id]
    );

    if (checkRequest.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Request not found or access denied'
      });
    }

    const request = checkRequest.rows[0];

    if (request.status !== 'in_progress') {
      return res.status(400).json({
        success: false,
        message: 'Cannot complete service. Service must be in progress.'
      });
    }

    // Mark provider as completed
    const result = await db.query(
      `UPDATE service_requests
      SET provider_completed = TRUE,
          final_price = $1,
          completed_at = CASE 
              WHEN driver_completed = TRUE THEN NOW() 
              ELSE completed_at 
          END,
          status = CASE 
              WHEN driver_completed = TRUE THEN 'completed' 
              ELSE 'awaiting_driver_confirmation' 
          END
      WHERE id = $2 
      RETURNING *`,
      [final_price, id]
    );


    // Update provider's total jobs
    await db.query(
      'UPDATE provider_profiles SET total_jobs = total_jobs + 1 WHERE user_id = $1',
      [provider_id]
    );

    // Notify driver
    const io = req.app.get('io');
    io.emit('service_completed', {
      request_id: id,
      driver_id: request.driver_id,
      final_price: final_price
    });

    res.status(200).json({
      success: true,
      message: 'Service completed successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Complete service error:', error);
    res.status(500).json({
      success: false,
      message: 'Error completing service',
      error: error.message
    });
  }
};

// Update provider availability and location
exports.updateAvailability = async (req, res) => {
  try {
    const user_id = req.user.id;
    const { is_available, latitude, longitude } = req.body;

    // Update provider profile - REMOVE updated_at
    const result = await db.query(
      `UPDATE provider_profiles 
       SET is_available = $1, 
           current_latitude = $2, 
           current_longitude = $3
       WHERE user_id = $4
       RETURNING *`,
      [is_available, latitude, longitude, user_id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Provider profile not found'
      });
    }

    // ✅ Get updated user data WITH is_approved
    const userResult = await db.query(
      `SELECT u.*, pp.business_name, pp.service_type, pp.license_number,
              pp.rating, pp.total_jobs, pp.is_available,
              pp.current_latitude, pp.current_longitude,
              pp.is_approved
       FROM users u
       LEFT JOIN provider_profiles pp ON u.id = pp.user_id
       WHERE u.id = $1`,
      [user_id]
    );

    res.status(200).json({
      success: true,
      message: `You are now ${is_available ? 'online' : 'offline'}`,
      data: userResult.rows[0]
    });

  } catch (error) {
    console.error('Update availability error:', error);
    res.status(500).json({
      success: false,
      message: 'Error updating availability',
      error: error.message
    });
  }
};
// Update provider location
exports.updateLocation = async (req, res) => {
  try {
    const { latitude, longitude } = req.body;
    const provider_id = req.user.id;

    if (!latitude || !longitude) {
      return res.status(400).json({
        success: false,
        message: 'Please provide latitude and longitude'
      });
    }

    const result = await db.query(
      'UPDATE provider_profiles SET current_latitude = $1, current_longitude = $2 WHERE user_id = $3 RETURNING *',
      [latitude, longitude, provider_id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Provider profile not found'
      });
    }

    res.status(200).json({
      success: true,
      message: 'Location updated successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Update location error:', error);
    res.status(500).json({
      success: false,
      message: 'Error updating location',
      error: error.message
    });
  }
};


// Decline a service request (no-op for now)
exports.declineRequest = async (req, res) => {
  try {
    const { id } = req.params;
    const provider_id = req.user.id;

    // Ensure request exists and is pending
    const checkRequest = await db.query(
      'SELECT id, status FROM service_requests WHERE id = $1',
      [id]
    );

    if (checkRequest.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Service request not found'
      });
    }

    const { status } = checkRequest.rows[0];
    if (status !== 'pending') {
      return res.status(400).json({
        success: false,
        message: 'Only pending requests can be declined'
      });
    }

    // Optionally: insert into a provider_declines table (future)
    // For now, just acknowledge
    return res.status(200).json({
      success: true,
      message: 'Request declined'
    });
  } catch (error) {
    console.error('Decline request error:', error);
    res.status(500).json({
      success: false,
      message: 'Error declining request',
      error: error.message
    });
  }
};

exports.getEarnings = async (req, res) => {
  try {
    const providerId = req.user.id;

    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const weekStart = new Date(today);
    weekStart.setDate(today.getDate() - today.getDay());

    const monthStart = new Date(today.getFullYear(), today.getMonth(), 1);

    const query = `
      SELECT final_price, completed_at
      FROM service_requests
      WHERE provider_id = $1 AND status = 'completed'
    `;
    const result = await db.query(query, [providerId]);

    const jobs = result.rows;

    const todayTotal = jobs.filter(j => new Date(j.completed_at) >= today)
                           .reduce((sum, j) => sum + Number(j.final_price || 0), 0);

    const weekTotal = jobs.filter(j => new Date(j.completed_at) >= weekStart)
                          .reduce((sum, j) => sum + Number(j.final_price || 0), 0);

    const monthTotal = jobs.filter(j => new Date(j.completed_at) >= monthStart)
                           .reduce((sum, j) => sum + Number(j.final_price || 0), 0);

    res.json({
      success: true,
      data: {
        today: todayTotal,
        week: weekTotal,
        month: monthTotal
      }
    });
  } catch (err) {
    console.error('Earnings error:', err);
    res.status(500).json({
      success: false,
      message: 'Failed to fetch earnings'
    });
  }
};


// Get provider reviews summary (average rating and total reviews)
exports.getProviderReviews = async (req, res) => {
  try {
    const provider_id = req.user.id;

    const result = await db.query(
      `SELECT 
        COALESCE(ROUND(AVG(r.rating)::numeric, 1), 0) as average_rating,
        COUNT(r.id) as total_reviews
       FROM reviews r
       WHERE r.reviewee_id = $1`,
      [provider_id]
    );

    const reviewData = result.rows[0];

    res.status(200).json({
      success: true,
      data: {
        average_rating: parseFloat(reviewData.average_rating),
        total_reviews: parseInt(reviewData.total_reviews)
      }
    });

  } catch (error) {
    console.error('Get provider reviews error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching reviews data',
      error: error.message
    });
  }
};


// Save completion checklist
exports.saveChecklist = async (req, res) => {
  try {
    const { id } = req.params;
    const { checklist } = req.body;
    const provider_id = req.user.id;

    // Verify the job belongs to this provider
    const checkJob = await db.query(
      'SELECT id FROM service_requests WHERE id = $1 AND provider_id = $2',
      [id, provider_id]
    );

    if (checkJob.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: 'Job not found or access denied'
      });
    }

    // Update the checklist
    const result = await db.query(
      'UPDATE service_requests SET completion_checklist = $1 WHERE id = $2 RETURNING *',
      [JSON.stringify(checklist), id]
    );

    res.status(200).json({
      success: true,
      message: 'Checklist saved successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Save checklist error:', error);
    res.status(500).json({
      success: false,
      message: 'Error saving checklist',
      error: error.message
    });
  }
};