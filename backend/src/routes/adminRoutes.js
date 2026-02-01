const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
// Re-using the same controller for admin logic for simplicity
const adminController = require('../controllers/adminController'); 
const { protect, isAdmin } = require('../middleware/authMiddleware');

// 1. Public Route: Admin Login (Uses the renamed function)
router.post('/login', adminController.loginAdmin); 

// --- SECURED ROUTES: All routes below this require a valid token AND admin user_type ---
// This ensures no driver or provider can access these endpoints
router.use(protect); 
router.use(isAdmin); 

// OBJECTIVE 1: USER & PROVIDER MANAGEMENT
router.get('/users/all', adminController.getAllUsers); 
router.put('/providers/:id/approve', adminController.approveProvider); 
// Note: /users/all also returns provider info due to LEFT JOIN in the controller

// OBJECTIVE 2: OPERATIONAL OVERSIGHT
router.get('/requests/all', adminController.getAllRequests); 
// TODO: Add route for overall Dashboard Stats

// ADD THIS NEW LINE:
router.get('/analytics/stats', adminController.getDashboardStats); 

// OBJECTIVE 3: CRITICAL INCIDENT MANAGEMENT
router.get('/sos/alerts', adminController.getSOSAlerts);

module.exports = router;