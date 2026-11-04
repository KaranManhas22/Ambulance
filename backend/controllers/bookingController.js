const Booking = require('../models/Booking');
const FareQuote = require('../models/FareQuote');
const FareDispute = require('../models/FareDispute');
const Driver = require('../models/Driver');
const ProviderRateCard = require('../models/ProviderRateCard');
const PricingPolicy = require('../models/PricingPolicy');
const { eligibleDriversFor, dispatchBooking } = require('../services/dispatchService');
const { recordAudit } = require('../services/auditService');
const {
  quoteClaimFilter, bookingAcceptanceFilter, canAccessBooking,
  canFinalizeFare, applyLockedCap
} = require('../services/bookingRules');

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
  let claimedQuote;
  try {
    const quoteId = String(req.body.quoteId || '').trim();
    if (!quoteId) return res.status(400).json({ message: 'A valid fare quote is required' });
    const existingActive = await Booking.exists({
      patientId: req.user._id,
      status: { $in: ACTIVE_STATUSES }
    });
    if (existingActive) return res.status(409).json({ message: 'You already have an active booking' });

    claimedQuote = await FareQuote.findOneAndUpdate(
      quoteClaimFilter(quoteId, req.user._id),
      { $set: { usedAt: new Date() } },
      { new: true }
    );
    if (!claimedQuote) {
      return res.status(409).json({ message: 'This quote is expired, already used, or belongs to another patient' });
    }
    const io = req.app.get('io');
    const requestedFacilities = claimedQuote.requestedFacilities.map(facility => ({
      facilityCode: facility.facilityCode,
      displayName: facility.displayName,
      available: false,
      verified: false,
      requested: true,
      used: false,
      chargeWhen: facility.chargeWhen,
      providerRatePaise: 0,
      platformMaximumPaise: facility.platformMaximumPaise,
      lockedMaximumChargePaise: facility.estimatedChargePaise,
      finalChargePaise: 0
    }));
    const booking = await Booking.create({
      patientId: req.user._id,
      patientName: req.user.fullName,
      patientPhoneNumber: req.user.phoneNumber,
      pickupLocation: claimedQuote.pickupLocation,
      destinationLocation: claimedQuote.destinationLocation,
      emergencyType: claimedQuote.ambulanceCategory,
      notes: String(req.body.notes || '').trim().slice(0, 500),
      pickupTitle: claimedQuote.pickupLocation.address,
      dropOffTitle: claimedQuote.destinationLocation.address,
      dropOffLatitude: claimedQuote.destinationLocation.latitude,
      dropOffLongitude: claimedQuote.destinationLocation.longitude,
      ambulanceTier: claimedQuote.ambulanceCategory,
      providerType: claimedQuote.providerType,
      pricingRegion: claimedQuote.pricingRegion,
      pricingState: claimedQuote.pricingState,
      pricingPolicyId: claimedQuote.pricingPolicyId,
      pricingPolicyVersion: claimedQuote.pricingPolicyVersion,
      quoteId: claimedQuote.quoteId,
      distanceMeters: claimedQuote.distanceMeters,
      routeDistanceMeters: claimedQuote.distanceMeters,
      baseFarePaise: claimedQuote.baseFarePaise,
      perKmRatePaise: claimedQuote.perKmRatePaise,
      includedKm: claimedQuote.includedKm,
      distanceFarePaise: claimedQuote.distanceFarePaise,
      requestedFacilities,
      includedEquipment: requestedFacilities.map(item => item.displayName),
      removedIncludedEquipment: [],
      addOns: requestedFacilities.map(item => item.displayName),
      facilityFarePaise: claimedQuote.facilityFarePaise,
      waitingChargePaise: claimedQuote.waitingChargePaise,
      nightChargePaise: claimedQuote.nightChargePaise,
      additionalChargePaise: claimedQuote.additionalChargePaise,
      grossFarePaise: claimedQuote.grossFarePaise,
      maximumPatientFarePaise: claimedQuote.maximumPatientFarePaise,
      patientPayablePaise: claimedQuote.patientPayablePaise,
      subsidyPaise: claimedQuote.subsidyPaise,
      providerContractDiscountPaise: claimedQuote.providerContractDiscountPaise,
      providerMaximumPayoutPaise: claimedQuote.providerMaximumPayoutPaise,
      capSettlementRule: claimedQuote.capSettlementRule,
      subsidyProgramCode: claimedQuote.subsidyProgramCode,
      currency: claimedQuote.currency,
      fareStatus: 'confirmed'
    });

    claimedQuote.bookingId = booking._id;
    await claimedQuote.save();

    await dispatchBooking(io, booking._id);

    res.status(201).json(booking);
  } catch (error) {
    if (claimedQuote && !claimedQuote.bookingId) {
      await FareQuote.updateOne({ _id: claimedQuote._id, bookingId: null }, { $set: { usedAt: null } }).catch(() => {});
    }
    res.status(500).json({ message: error.message });
  }
};

exports.getPendingBookings = async (req, res) => {
  try {
    if (req.user.verificationStatus !== 'approved' || !req.user.isOnline) {
      return res.status(403).json({ message: 'Only approved, online drivers can view requests' });
    }
    const bookings = await Booking.find({
      status: { $in: ['pending', 'searching'] },
      pricingRegion: req.user.serviceRegion.region,
      pricingState: req.user.serviceRegion.state,
      ambulanceTier: req.user.category,
      providerType: req.user.providerType,
      offeredDriverIds: req.user._id
    })
      .select('-patientPhoneNumber')
      .sort({ createdAt: -1 });
    res.json(bookings);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.acceptBooking = async (req, res) => {
  try {
    if (req.user.verificationStatus !== 'approved' || !req.user.isOnline) {
      return res.status(403).json({ message: 'Only approved, online drivers can accept requests' });
    }
    const { bookingId } = req.params;
    const io = req.app.get('io');

    const candidate = await Booking.findOne(bookingAcceptanceFilter(bookingId, req.user._id));
    if (!candidate) return res.status(409).json({ message: 'This request is no longer available' });
    if (candidate.pricingRegion !== req.user.serviceRegion.region ||
        candidate.pricingState !== req.user.serviceRegion.state ||
        candidate.ambulanceTier !== req.user.category ||
        candidate.providerType !== req.user.providerType) {
      return res.status(403).json({ message: 'This request does not match your approved service profile' });
    }
    const activeTrip = await Booking.exists({ driverId: req.user._id, status: { $in: ACTIVE_STATUSES } });
    if (activeTrip) return res.status(409).json({ message: 'Complete your active trip before accepting another' });
    const eligible = await eligibleDriversFor(candidate);
    if (!eligible.some(item => String(item.driver._id) === String(req.user._id))) {
      return res.status(409).json({ message: 'Your location or eligibility no longer matches this request' });
    }
    const card = await ProviderRateCard.findOne({ driverId: req.user._id, status: 'approved' });
    if (!card) return res.status(403).json({ message: 'An approved rate card is required' });
    const verifiedFacilities = req.user.availableFacilities.filter(item => item.available && item.verified);
    for (const requested of candidate.requestedFacilities) {
      const available = verifiedFacilities.find(item => item.facilityCode === requested.facilityCode);
      const rate = card.facilityRates.find(item => item.facilityCode === requested.facilityCode && item.status === 'approved');
      if (!available || !rate || rate.approvedRatePaise > requested.platformMaximumPaise) {
        return res.status(409).json({ message: `Your verified rate card cannot fulfil ${requested.displayName}` });
      }
      requested.available = true;
      requested.verified = true;
      requested.providerRatePaise = rate.approvedRatePaise;
    }
    const availableSnapshot = verifiedFacilities.map(item => {
      const requested = candidate.requestedFacilities.find(facility => facility.facilityCode === item.facilityCode);
      return requested || {
        facilityCode: item.facilityCode,
        displayName: item.facilityCode,
        available: true,
        verified: true,
        requested: false,
        used: false,
        chargeWhen: 'used',
        providerRatePaise: 0,
        platformMaximumPaise: 0,
        lockedMaximumChargePaise: 0,
        finalChargePaise: 0
      };
    });

    // Atomic conditional update ensures that two drivers can never win the same request.
    const booking = await Booking.findOneAndUpdate(
      { ...bookingAcceptanceFilter(bookingId, req.user._id) },
      { $set: {
        driverId: req.user._id,
        driverName: req.user.fullName,
        driverVehicle: req.user.vehicleRegistration,
        driverPhoneNumber: req.user.phoneNumber,
        status: 'accepted',
        acceptedAt: new Date(),
        requestedFacilities: candidate.requestedFacilities,
        availableFacilities: availableSnapshot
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
    emitToOfferedDrivers(io, booking, 'bookingRemoved', bookingId);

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

    if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
        !Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
      return res.status(400).json({ message: 'Valid latitude and longitude are required' });
    }

    const booking = await Booking.findById(bookingId);

    if (booking && booking.driverId && booking.driverId.toString() === req.user._id.toString()) {
      booking.driverLatitude = latitude;
      booking.driverLongitude = longitude;
      booking.driverLocationUpdatedAt = new Date();
      await Driver.findByIdAndUpdate(req.user._id, {
        location: { type: 'Point', coordinates: [longitude, latitude] },
        locationUpdatedAt: booking.driverLocationUpdatedAt
      });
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
    emitToOfferedDrivers(io, booking, 'bookingRemoved', booking._id.toString());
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
    if (['en_route', 'arrived', 'picked_up', 'heading_to_hospital', 'reached_hospital'].includes(nextStatus)) {
      booking.fareStatus = 'in_progress';
    }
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

exports.startFacility = async (req, res) => {
  try {
    const booking = await assignedBooking(req.params.bookingId, req.user._id);
    if (!booking) return res.status(404).json({ message: 'Assigned booking not found' });
    if (!['arrived', 'picked_up', 'heading_to_hospital'].includes(booking.status)) {
      return res.status(409).json({ message: 'Facilities can only be started during an active patient journey' });
    }
    const facilityCode = String(req.body.facilityCode || '');
    const requested = booking.requestedFacilities.find(item => item.facilityCode === facilityCode);
    if (!requested || !requested.available || !requested.verified) {
      return res.status(400).json({ message: 'This facility was not requested and verified for the booking' });
    }
    if (booking.usedFacilities.some(item => item.facilityCode === facilityCode && !item.stoppedAt)) {
      return res.status(409).json({ message: 'This facility is already in use' });
    }
    requested.used = true;
    booking.usedFacilities.push({
      facilityCode,
      displayName: requested.displayName,
      startedAt: new Date(),
      providerRatePaise: requested.providerRatePaise,
      finalChargePaise: 0
    });
    await booking.save();
    await recordAudit(req, 'booking_facility_started', 'Booking', booking._id, null, { facilityCode });
    req.app.get('io').to(`user:${booking.patientId}`).to(`booking:${booking._id}`).emit('bookingStatusUpdated', booking);
    res.json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.stopFacility = async (req, res) => {
  try {
    const booking = await assignedBooking(req.params.bookingId, req.user._id);
    if (!booking) return res.status(404).json({ message: 'Assigned booking not found' });
    const facilityCode = String(req.body.facilityCode || '');
    const usage = [...booking.usedFacilities].reverse().find(
      item => item.facilityCode === facilityCode && !item.stoppedAt
    );
    if (!usage) return res.status(409).json({ message: 'This facility is not currently in use' });
    usage.stoppedAt = new Date();
    await booking.save();
    await recordAudit(req, 'booking_facility_stopped', 'Booking', booking._id, null, { facilityCode });
    res.json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.finalizeFare = async (req, res) => {
  try {
    const booking = await assignedBooking(req.params.bookingId, req.user._id);
    if (!booking) return res.status(404).json({ message: 'Assigned booking not found' });
    if (!['reached_hospital', 'completed'].includes(booking.status)) {
      return res.status(409).json({ message: 'Fare can only be finalized after reaching the destination' });
    }
    if (!canFinalizeFare(booking.fareStatus)) {
      return res.status(409).json({ message: 'This fare has already been finalized' });
    }
    const paymentMethod = String(req.body.paymentMethod || 'unpaid');
    if (!['cash', 'upi_direct', 'unpaid', 'waived', 'subsidized'].includes(paymentMethod)) {
      return res.status(400).json({ message: 'Invalid payment method' });
    }
    const policy = await PricingPolicy.findById(booking.pricingPolicyId);
    if (!policy) return res.status(409).json({ message: 'The booking pricing policy snapshot cannot be verified' });

    let facilityFarePaise = 0;
    for (const facility of booking.requestedFacilities) {
      const wasUsed = booking.usedFacilities.some(usage => usage.facilityCode === facility.facilityCode);
      const shouldCharge = wasUsed || facility.chargeWhen === 'reserved';
      facility.used = wasUsed;
      facility.finalChargePaise = shouldCharge
        ? Math.min(facility.providerRatePaise, facility.platformMaximumPaise, facility.lockedMaximumChargePaise || facility.platformMaximumPaise)
        : 0;
      facilityFarePaise += facility.finalChargePaise;
    }
    booking.usedFacilities.forEach(usage => {
      if (!usage.stoppedAt) usage.stoppedAt = new Date();
      const requested = booking.requestedFacilities.find(item => item.facilityCode === usage.facilityCode);
      usage.finalChargePaise = requested?.finalChargePaise || 0;
    });

    let waitingChargePaise = 0;
    if (booking.arrivedAt && booking.pickedUpAt && policy.waitingCharge.perMinutePaise > 0) {
      const elapsedMinutes = Math.max(0, (booking.pickedUpAt - booking.arrivedAt) / 60000);
      const chargeableMinutes = Math.max(0, Math.ceil(elapsedMinutes - policy.waitingCharge.includedMinutes));
      waitingChargePaise = Math.min(
        chargeableMinutes * policy.waitingCharge.perMinutePaise,
        policy.waitingCharge.maximumPaise
      );
    }
    const grossFarePaise = booking.baseFarePaise + booking.distanceFarePaise + facilityFarePaise +
      waitingChargePaise + booking.nightChargePaise + booking.additionalChargePaise;
    const capped = applyLockedCap(booking, grossFarePaise);

    booking.facilityFarePaise = facilityFarePaise;
    booking.waitingChargePaise = waitingChargePaise;
    booking.grossFarePaise = grossFarePaise;
    booking.patientPayablePaise = paymentMethod === 'waived' ? 0 : capped.patientPayablePaise;
    booking.subsidyPaise = paymentMethod === 'waived' ? grossFarePaise : capped.subsidyPaise;
    booking.providerContractDiscountPaise = capped.providerContractDiscountPaise;
    booking.providerPayoutPaise = capped.providerPayoutPaise;
    booking.fareStatus = ['cash', 'upi_direct'].includes(paymentMethod) ? 'paid' : 'finalized';
    booking.invoice = {
      invoiceNumber: `RESQ-${new Date().toISOString().slice(0, 10).replaceAll('-', '')}-${booking._id.toString().slice(-8).toUpperCase()}`,
      issuedAt: new Date(),
      paymentMethod,
      baseFarePaise: booking.baseFarePaise,
      distanceFarePaise: booking.distanceFarePaise,
      facilityFarePaise,
      waitingChargePaise,
      nightChargePaise: booking.nightChargePaise,
      grossFarePaise,
      maximumPatientFarePaise: booking.maximumPatientFarePaise,
      patientPayablePaise: booking.patientPayablePaise,
      subsidyPaise: booking.subsidyPaise,
      providerContractDiscountPaise: booking.providerContractDiscountPaise,
      providerPayoutPaise: booking.providerPayoutPaise,
      currency: booking.currency
    };
    await booking.save();
    await recordAudit(req, 'booking_fare_finalized', 'Booking', booking._id, null, booking.invoice.toObject?.() || booking.invoice);
    req.app.get('io').to(`user:${booking.patientId}`).to(`booking:${booking._id}`).emit('fareFinalized', booking);
    res.json(booking);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.getInvoice = async (req, res) => {
  try {
    const booking = await Booking.findById(req.params.bookingId);
    if (!booking) return res.status(404).json({ message: 'Booking not found' });
    if (!canAccessBooking(req.user, booking)) return res.status(403).json({ message: 'You cannot view this invoice' });
    if (!booking.invoice) return res.status(404).json({ message: 'The invoice has not been generated yet' });
    res.json({
      bookingId: booking._id,
      patientName: booking.patientName,
      driverName: booking.driverName,
      pickupTitle: booking.pickupTitle,
      dropOffTitle: booking.dropOffTitle,
      requestedFacilities: booking.requestedFacilities,
      usedFacilities: booking.usedFacilities,
      invoice: booking.invoice
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.createFareDispute = async (req, res) => {
  try {
    const booking = await Booking.findById(req.params.bookingId);
    if (!booking) return res.status(404).json({ message: 'Booking not found' });
    if (req.user.role !== 'user' || booking.patientId.toString() !== req.user._id.toString()) {
      return res.status(403).json({ message: 'Only the patient can dispute this fare' });
    }
    if (!booking.invoice) return res.status(409).json({ message: 'A fare can only be disputed after invoicing' });
    const existing = await FareDispute.exists({ bookingId: booking._id, patientId: req.user._id, status: { $in: ['open', 'under_review'] } });
    if (existing) return res.status(409).json({ message: 'An open dispute already exists for this booking' });
    const dispute = await FareDispute.create({
      bookingId: booking._id,
      patientId: req.user._id,
      reasonCode: req.body.reasonCode,
      details: req.body.details
    });
    booking.fareStatus = 'disputed';
    await booking.save();
    res.status(201).json(dispute);
  } catch (error) {
    res.status(error.name === 'ValidationError' ? 400 : 500).json({ message: error.message });
  }
};

function assignedBooking(bookingId, driverId) {
  return Booking.findOne({ _id: bookingId, driverId });
}

function emitToOfferedDrivers(io, booking, event, payload) {
  (booking.offeredDriverIds || []).forEach(driverId => io.to(`driver:${driverId}`).emit(event, payload));
}
