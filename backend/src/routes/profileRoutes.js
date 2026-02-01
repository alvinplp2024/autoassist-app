const express = require('express');
const router = express.Router();
const db = require('../config/db');
const profileController = require('../controllers/profileController');
const { protect, isDriver, isProvider } = require('../middleware/authMiddleware');

// All routes require authentication
router.use(protect);

// Get profile (works for both driver and provider)
router.get('/', profileController.getProfile);

// Update profile photo
router.put('/photo', profileController.updateProfilePhoto);

// Driver-specific routes
router.put('/driver', isDriver, profileController.updateDriverProfile);

// Provider-specific routes
router.put('/provider', isProvider, profileController.updateProviderProfile);




module.exports = router;