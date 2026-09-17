const Booking = require('../models/Booking');

exports.createBooking = async (req, res) => {
  try {
    const { pickupLocation, destinationLocation, emergencyType, notes } = req.body;
    const io = req.app.get('io');

    const booking = await Booking.create({
      patientId: req.user._id,
      pickupLocation,
      destinationLocation,
      emergencyType,
      notes
    });

    // Broadcast new booking to all drivers
    io.to('drivers').emit('newBooking', booking);

    res.status(201).json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.getPendingBookings = async (req, res) => {
  try {
    const bookings = await Booking.find({ status: 'pending' }).populate('patientId', 'fullName phoneNumber bloodGroup');
    res.json(bookings);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.acceptBooking = async (req, res) => {
  try {
    const { bookingId } = req.params;
    const io = req.app.get('io');

    const booking = await Booking.findById(bookingId);

    if (!booking) {
      return res.status(404).json({ message: 'Booking not found' });
    }

    if (booking.status !== 'pending') {
      return res.status(400).json({ message: 'Booking already accepted' });
    }

    booking.driverId = req.user._id;
    booking.status = 'accepted';
    await booking.save();

    // Notify patient
    io.to(booking.patientId.toString()).emit('bookingAccepted', {
      bookingId: booking._id,
      driver: {
        id: req.user._id,
        fullName: req.user.fullName,
        phoneNumber: req.user.phoneNumber,
        vehicleRegistration: req.user.vehicleRegistration,
      }
    });

    // Notify other drivers to remove it from their lists
    io.to('drivers').emit('bookingRemoved', bookingId);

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

    if (booking && booking.driverId.toString() === req.user._id.toString()) {
      // Notify patient of live location
      io.to(booking.patientId.toString()).emit('driverLocationUpdate', {
        latitude,
        longitude
      });
      res.status(200).json({ message: 'Location updated' });
    } else {
      res.status(404).json({ message: 'Booking not found or not assigned to you' });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
