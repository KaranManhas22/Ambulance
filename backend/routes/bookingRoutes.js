const express = require('express');
const router = express.Router();
const {
  createBooking, getPendingBookings, acceptBooking, updateBookingLocation,
  getMyBookings, getActiveBooking, getBookingById, cancelBooking, updateBookingStatus
} = require('../controllers/bookingController');
const { protect } = require('../middlewares/authMiddleware');

router.route('/')
  .post(protect, createBooking)
  .get(protect, getPendingBookings); // Drivers call this

router.get('/mine', protect, getMyBookings);
router.get('/active', protect, getActiveBooking);
router.get('/:bookingId', protect, getBookingById);
router.put('/:bookingId/accept', protect, acceptBooking);
router.put('/:bookingId/location', protect, updateBookingLocation);
router.put('/:bookingId/status', protect, updateBookingStatus);
router.put('/:bookingId/cancel', protect, cancelBooking);

module.exports = router;
