const express = require('express');
const { getRateCard, updateRateCard, updateAvailability, updateLocation } = require('../controllers/driverController');
const { protect, authorizeRoles } = require('../middlewares/authMiddleware');

const router = express.Router();
router.use(protect, authorizeRoles('driver'));
router.route('/rate-card').get(getRateCard).put(updateRateCard);
router.put('/availability', updateAvailability);
router.put('/location', updateLocation);

module.exports = router;
