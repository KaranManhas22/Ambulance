const express = require('express');
const router = express.Router();
const {
  createBooking, getPendingBookings, acceptBooking, updateBookingLocation,
  getMyBookings, getActiveBooking, getBookingById, cancelBooking, updateBookingStatus,
  startFacility, stopFacility, finalizeFare, getInvoice, createFareDispute
} = require('../controllers/bookingController');
const { protect, authorizeRoles } = require('../middlewares/authMiddleware');

router.post('/', protect, authorizeRoles('user'), createBooking);
router.get('/', protect, authorizeRoles('driver'), getPendingBookings);

router.get('/mine', protect, getMyBookings);
router.get('/active', protect, getActiveBooking);
router.get('/:bookingId', protect, getBookingById);
router.put('/:bookingId/accept', protect, authorizeRoles('driver'), acceptBooking);
router.put('/:bookingId/location', protect, authorizeRoles('driver'), updateBookingLocation);
router.put('/:bookingId/status', protect, authorizeRoles('driver'), updateBookingStatus);
router.put('/:bookingId/cancel', protect, authorizeRoles('user'), cancelBooking);
router.post('/:bookingId/facilities/start', protect, authorizeRoles('driver'), startFacility);
router.post('/:bookingId/facilities/stop', protect, authorizeRoles('driver'), stopFacility);
router.post('/:bookingId/fare/finalize', protect, authorizeRoles('driver'), finalizeFare);
router.get('/:bookingId/invoice', protect, authorizeRoles('user', 'driver', 'admin'), getInvoice);
router.post('/:bookingId/fare-dispute', protect, authorizeRoles('user'), createFareDispute);

module.exports = router;
