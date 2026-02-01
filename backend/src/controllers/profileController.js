const db = require('../config/db');

// Get user profile (works for both driver and provider)
exports.getProfile = async (req, res) => {
  try {
    const user_id = req.user.id;
    const user_type = req.user.user_type;

    if (user_type === 'driver') {
      // Get driver profile
      const result = await db.query(
        `SELECT u.*, dp.license_number, dp.vehicle_make, dp.vehicle_model, 
                dp.vehicle_year, dp.vehicle_plate
         FROM users u
         LEFT JOIN driver_profiles dp ON u.id = dp.user_id
         WHERE u.id = $1`,
        [user_id]
      );

      if (result.rows.length === 0) {
        return res.status(404).json({
          success: false,
          message: 'Profile not found'
        });
      }

      res.status(200).json({
        success: true,
        data: result.rows[0]
      });

    } else if (user_type === 'provider') {
      // ✅ FIXED: Get provider profile WITH is_approved
      const result = await db.query(
        `SELECT u.*, pp.business_name, pp.service_type, pp.license_number,
                pp.rating, pp.total_jobs, pp.is_available,
                pp.current_latitude, pp.current_longitude,
                pp.is_approved  -- ← ADD THIS LINE
         FROM users u
         LEFT JOIN provider_profiles pp ON u.id = pp.user_id
         WHERE u.id = $1`,
        [user_id]
      );

      if (result.rows.length === 0) {
        return res.status(404).json({
          success: false,
          message: 'Profile not found'
        });
      }

      res.status(200).json({
        success: true,
        data: result.rows[0]
      });

    } else {
      return res.status(400).json({
        success: false,
        message: 'Invalid user type'
      });
    }

  } catch (error) {
    console.error('Get profile error:', error);
    res.status(500).json({
      success: false,
      message: 'Error fetching profile',
      error: error.message
    });
  }
};

// Update driver profile
exports.updateDriverProfile = async (req, res) => {
  try {
    const user_id = req.user.id;
    const {
      full_name,
      email,
      license_number,
      vehicle_make,
      vehicle_model,
      vehicle_year,
      vehicle_plate
    } = req.body;

    // Update user table
    if (full_name || email) {
      await db.query(
        'UPDATE users SET full_name = COALESCE($1, full_name), email = COALESCE($2, email), updated_at = NOW() WHERE id = $3',
        [full_name, email, user_id]
      );
    }

    // Check if driver profile exists
    const checkProfile = await db.query(
      'SELECT * FROM driver_profiles WHERE user_id = $1',
      [user_id]
    );

    if (checkProfile.rows.length === 0) {
      // Create new driver profile
      await db.query(
        `INSERT INTO driver_profiles (user_id, license_number, vehicle_make, vehicle_model, vehicle_year, vehicle_plate)
         VALUES ($1, $2, $3, $4, $5, $6)`,
        [user_id, license_number, vehicle_make, vehicle_model, vehicle_year, vehicle_plate]
      );
    } else {
      // Update existing driver profile
      await db.query(
        `UPDATE driver_profiles 
         SET license_number = COALESCE($1, license_number),
             vehicle_make = COALESCE($2, vehicle_make),
             vehicle_model = COALESCE($3, vehicle_model),
             vehicle_year = COALESCE($4, vehicle_year),
             vehicle_plate = COALESCE($5, vehicle_plate)
         WHERE user_id = $6`,
        [license_number, vehicle_make, vehicle_model, vehicle_year, vehicle_plate, user_id]
      );
    }

    // Get updated profile
    const result = await db.query(
      `SELECT u.*, dp.license_number, dp.vehicle_make, dp.vehicle_model, 
              dp.vehicle_year, dp.vehicle_plate
       FROM users u
       LEFT JOIN driver_profiles dp ON u.id = dp.user_id
       WHERE u.id = $1`,
      [user_id]
    );

    res.status(200).json({
      success: true,
      message: 'Profile updated successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Update driver profile error:', error);
    res.status(500).json({
      success: false,
      message: 'Error updating profile',
      error: error.message
    });
  }
};

// Update provider profile
exports.updateProviderProfile = async (req, res) => {
  try {
    const user_id = req.user.id;
    const {
      full_name,
      email,
      business_name,
      service_type,
      license_number
    } = req.body;

    // Update user table
    if (full_name || email) {
      await db.query(
        'UPDATE users SET full_name = COALESCE($1, full_name), email = COALESCE($2, email), updated_at = NOW() WHERE id = $3',
        [full_name, email, user_id]
      );
    }

    // Check if provider profile exists
    const checkProfile = await db.query(
      'SELECT * FROM provider_profiles WHERE user_id = $1',
      [user_id]
    );

    if (checkProfile.rows.length === 0) {
      // Create new provider profile
      if (!service_type) {
        return res.status(400).json({
          success: false,
          message: 'Service type is required for new provider profile'
        });
      }

      await db.query(
        `INSERT INTO provider_profiles (user_id, business_name, service_type, license_number)
         VALUES ($1, $2, $3, $4)`,
        [user_id, business_name, service_type, license_number]
      );
    } else {
      // Update existing provider profile
      await db.query(
        `UPDATE provider_profiles 
         SET business_name = COALESCE($1, business_name),
             service_type = COALESCE($2, service_type),
             license_number = COALESCE($3, license_number)
         WHERE user_id = $4`,
        [business_name, service_type, license_number, user_id]
      );
    }

    // ✅ FIXED: Get updated profile WITH is_approved
    const result = await db.query(
      `SELECT u.*, pp.business_name, pp.service_type, pp.license_number,
              pp.rating, pp.total_jobs, pp.is_available,
              pp.is_approved  -- ← ADD THIS LINE
       FROM users u
       LEFT JOIN provider_profiles pp ON u.id = pp.user_id
       WHERE u.id = $1`,
      [user_id]
    );

    res.status(200).json({
      success: true,
      message: 'Profile updated successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Update provider profile error:', error);
    res.status(500).json({
      success: false,
      message: 'Error updating profile',
      error: error.message
    });
  }
};

// Update profile photo
exports.updateProfilePhoto = async (req, res) => {
  try {
    const user_id = req.user.id;
    const { profile_photo } = req.body;

    if (!profile_photo) {
      return res.status(400).json({
        success: false,
        message: 'Please provide profile photo URL'
      });
    }

    const result = await db.query(
      'UPDATE users SET profile_photo = $1, updated_at = NOW() WHERE id = $2 RETURNING *',
      [profile_photo, user_id]
    );

    res.status(200).json({
      success: true,
      message: 'Profile photo updated successfully',
      data: result.rows[0]
    });

  } catch (error) {
    console.error('Update photo error:', error);
    res.status(500).json({
      success: false,
      message: 'Error updating profile photo',
      error: error.message
    });
  }
};

