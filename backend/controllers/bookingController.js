const Booking = require('../models/Booking');

const ACTIVE_STATUSES = [
  'pending', 'searching', 'accepted', 'en_route', 'arrived', 'picked_up',
  'heading_to_hospital', 'reached_hospital'
];

const NEXT_DRIVER_STATUS = {
  accepted: 'en_route',
  en_route: 'arrived',
  arrived: 'picked_up',
  picked_up: 'heading_to_hospital',
  heading_to_hospital: 'reached_hospital',
  reached_hospital: 'completed'
};

const STATUS_TIMESTAMP = {
  en_route: 'enRouteAt',
  arrived: 'arrivedAt',
  picked_up: 'pickedUpAt',
  reached_hospital: 'hospitalArrivalAt',
  completed: 'completedAt'
};

exports.createBooking = async (req, res) => {
  try {
    if (req.user.role === 'driver') {
      return res.status(403).json({ message: 'Only patients can create bookings' });
    }

    const {
      pickupLocation, destinationLocation, emergencyType, notes,
      pickupTitle, dropOffTitle, dropOffLatitude, dropOffLongitude,
      ambulanceTier, includedEquipment, removedIncludedEquipment, addOns,
      estimatedFare, routeDistanceMeters, expectedTravelTimeSeconds
    } = req.body;
    const io = req.app.get('io');

    if (!pickupLocation?.address || !destinationLocation?.address ||
        !Number.isFinite(destinationLocation?.latitude) || !Number.isFinite(destinationLocation?.longitude)) {
      return res.status(400).json({ message: 'Valid pickup and destination locations are required' });
    }

    const booking = await Booking.create({
      patientId: req.user._id,
      patientName: req.user.fullName,
      patientPhoneNumber: req.user.phoneNumber,
      pickupLocation,
      destinationLocation,
      emergencyType: emergencyType || ambulanceTier,
      notes,
      pickupTitle: pickupTitle || pickupLocation.address,
      dropOffTitle: dropOffTitle || destinationLocation.address,
      dropOffLatitude: dropOffLatitude ?? destinationLocation.latitude,
      dropOffLongitude: dropOffLongitude ?? destinationLocation.longitude,
      ambulanceTier: ambulanceTier || emergencyType,
      includedEquipment,
      removedIncludedEquipment,
      addOns,
      estimatedFare,
      routeDistanceMeters,
      expectedTravelTimeSeconds
    });

    const dispatchPreview = booking.toObject();
    delete dispatchPreview.patientPhoneNumber;
    io.to('drivers:available').emit('newBooking', dispatchPreview);

    res.status(201).json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.getPendingBookings = async (req, res) => {
  try {
    if (req.user.role !== 'driver') {
      return res.status(403).json({ message: 'Only drivers can view pending bookings' });
    }
    const bookings = await Booking.find({ status: { $in: ['pending', 'searching'] } })
      .select('-patientPhoneNumber')
      .sort({ createdAt: -1 });
    res.json(bookings);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.acceptBooking = async (req, res) => {
  try {
    if (req.user.role !== 'driver') {
      return res.status(403).json({ message: 'Only drivers can accept bookings' });
    }
    const { bookingId } = req.params;
    const io = req.app.get('io');

    // Atomic conditional update ensures that two drivers can never win the same request.
    const booking = await Booking.findOneAndUpdate(
      { _id: bookingId, status: { $in: ['pending', 'searching'] } },
      { $set: {
        driverId: req.user._id,
        driverName: req.user.fullName,
        driverVehicle: req.user.vehicleRegistration,
        driverPhoneNumber: req.user.phoneNumber,
        status: 'accepted',
        acceptedAt: new Date()
      } },
      { new: true }
    );

    if (!booking) return res.status(409).json({ message: 'This request has already been accepted' });

    // Notify patient
    io.to(`user:${booking.patientId}`).emit('bookingAccepted', {
      bookingId: booking._id,
      driver: {
        id: req.user._id,
        fullName: req.user.fullName,
        phoneNumber: req.user.phoneNumber,
        vehicleRegistration: req.user.vehicleRegistration,
      }
    });

    // Notify other drivers to remove it from their lists
    io.to('drivers:available').emit('bookingRemoved', bookingId);

    res.json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateBookingLocation = async (req, res) => {
  try {
    const { bookingId } = req.params;
    const { latitude, longitude } = req.body;
    const io = req.app.get('io');

    const booking = await Booking.findById(bookingId);

    if (booking && booking.driverId && booking.driverId.toString() === req.user._id.toString()) {
      booking.driverLatitude = latitude;
      booking.driverLongitude = longitude;
      booking.driverLocationUpdatedAt = new Date();
      await booking.save();
      // Notify patient of live location
      io.to(`user:${booking.patientId}`).to(`booking:${booking._id}`).emit('driverLocationUpdate', {
        bookingId: booking._id,
        latitude,
        longitude,
        timestamp: booking.driverLocationUpdatedAt
      });
      res.status(200).json({ message: 'Location updated' });
    } else {
      res.status(404).json({ message: 'Booking not found or not assigned to you' });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.getMyBookings = async (req, res) => {
  try {
    const filter = req.user.role === 'driver'
      ? { driverId: req.user._id }
      : { patientId: req.user._id };
    const bookings = await Booking.find(filter).sort({ createdAt: -1 }).limit(100);
    res.json(bookings);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.getActiveBooking = async (req, res) => {
  try {
    const ownership = req.user.role === 'driver'
      ? { driverId: req.user._id }
      : { patientId: req.user._id };
    const booking = await Booking.findOne({ ...ownership, status: { $in: ACTIVE_STATUSES } })
      .sort({ createdAt: -1 });
    res.json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.getBookingById = async (req, res) => {
  try {
    const booking = await Booking.findById(req.params.bookingId);
    if (!booking) return res.status(404).json({ message: 'Booking not found' });

    const userId = req.user._id.toString();
    const canView = booking.patientId.toString() === userId || booking.driverId?.toString() === userId;
    if (!canView) return res.status(403).json({ message: 'You cannot view this booking' });

    res.json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.cancelBooking = async (req, res) => {
  try {
    const booking = await Booking.findById(req.params.bookingId);
    if (!booking) return res.status(404).json({ message: 'Booking not found' });
    if (booking.patientId.toString() !== req.user._id.toString()) {
      return res.status(403).json({ message: 'Only the patient can cancel this booking' });
    }
    if (!['pending', 'searching', 'accepted', 'en_route'].includes(booking.status)) {
      return res.status(400).json({ message: 'This booking can no longer be cancelled' });
    }

    booking.status = 'cancelled_by_patient';
    booking.cancelledAt = new Date();
    booking.cancellationReason = String(req.body.reason || '').trim().slice(0, 250);
    await booking.save();

    const io = req.app.get('io');
    io.to('drivers:available').emit('bookingRemoved', booking._id.toString());
    if (booking.driverId) io.to(`driver:${booking.driverId}`).emit('bookingCancelled', booking);
    res.json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateBookingStatus = async (req, res) => {
  try {
    if (req.user.role !== 'driver') {
      return res.status(403).json({ message: 'Only drivers can update booking status' });
    }
    const booking = await Booking.findOne({ _id: req.params.bookingId, driverId: req.user._id });
    if (!booking) return res.status(404).json({ message: 'Assigned booking not found' });

    const nextStatus = NEXT_DRIVER_STATUS[booking.status];
    if (!nextStatus || req.body.status !== nextStatus) {
      return res.status(409).json({ message: `Booking cannot move from ${booking.status} to ${req.body.status}` });
    }

    booking.status = nextStatus;
    const timestampField = STATUS_TIMESTAMP[nextStatus];
    if (timestampField) booking[timestampField] = new Date();
    await booking.save();
    const io = req.app.get('io');
    io.to(`user:${booking.patientId}`).to(`booking:${booking._id}`).emit('bookingStatusUpdated', booking);
    res.json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
