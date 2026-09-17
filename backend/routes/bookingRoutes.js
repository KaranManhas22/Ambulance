const express = require('express');
const router = express.Router();
const { createBooking, getPendingBookings, acceptBooking, updateBookingLocation } = require('../controllers/bookingController');
const { protect } = require('../middlewares/authMiddleware');

router.route('/')
  .post(protect, createBooking)
  .get(protect, getPendingBookings); // Drivers call this

router.put('/:bookingId/accept', protect, acceptBooking);
router.put('/:bookingId/location', protect, updateBookingLocation);

module.exports = router;
