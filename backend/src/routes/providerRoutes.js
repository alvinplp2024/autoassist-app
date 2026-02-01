const express = require('express');
const router = express.Router();
const providerController = require('../controllers/providerController');
const enhancedProviderController = require('../controllers/enhancedProviderController');
const { protect, isProvider } = require('../middleware/authMiddleware');

// All routes require authentication and provider role
router.use(protect);
router.use(isProvider);

// Get pending requests for provider's service type
router.get('/pending-requests', protect, isProvider, providerController.getPendingRequests);

// Accept a service request - CHANGED TO POST
router.post('/accept/:id', protect, isProvider, providerController.acceptRequest);

// Get provider's jobs (accepted/in-progress/completed)
router.get('/my-jobs', protect, isProvider, providerController.getMyJobs);


// Add this route alongside your existing provider routes
router.get('/active-jobs', protect, isProvider, providerController.getActiveJobs);

// Start service (arrived and working)
router.put('/start/:id', protect, isProvider, providerController.startService);

// Complete service
router.put('/complete/:id', providerController.completeService);

// Update availability (online/offline)
router.put('/availability', providerController.updateAvailability);

// Update location
router.put('/location', providerController.updateLocation);

// decline
router.put('/decline/:id', providerController.declineRequest);

//EARNING
router.get('/earnings', protect, isProvider, providerController.getEarnings);

router.get('/reviews', protect, isProvider, providerController.getProviderReviews);

router.put('/:id/checklist', protect, isProvider, providerController.saveChecklist);

// Enhanced provider routes
router.get('/today-stats', enhancedProviderController.getTodayStats);
router.get('/analytics', enhancedProviderController.getProviderAnalytics);

module.exports = router;