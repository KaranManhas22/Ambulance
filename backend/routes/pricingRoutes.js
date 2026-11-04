const express = require('express');
const { getActivePolicy } = require('../controllers/pricingController');
const { protect, authorizeRoles } = require('../middlewares/authMiddleware');

const router = express.Router();
router.get('/policy', protect, authorizeRoles('user', 'driver', 'admin'), getActivePolicy);

module.exports = router;
