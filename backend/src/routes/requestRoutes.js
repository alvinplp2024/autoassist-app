const express = require('express');
const router = express.Router();
const requestController = require('../controllers/requestController');
const { protect, isDriver } = require('../middleware/authMiddleware');

// All routes require authentication
router.use(protect);

// Driver routes (only drivers can access)
router.post('/create', isDriver, requestController.createRequest);
router.get('/current', isDriver, requestController.getCurrentRequest);
router.get('/my-requests', isDriver, requestController.getMyRequests);
router.put('/cancel/:id', isDriver, requestController.cancelRequest);

// Shared routes (both driver and provider can access)
router.get('/find-providers', requestController.findNearbyProviders);

// 🟢 New route — Driver confirms completion
router.post('/:id/confirm-completion', isDriver, requestController.confirmCompletion);

// This must be last to avoid catching other routes
router.get('/:id', requestController.getRequestById);

module.exports = router;
