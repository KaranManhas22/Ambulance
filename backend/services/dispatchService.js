const Driver = require('../models/Driver');
const Booking = require('../models/Booking');
const ProviderRateCard = require('../models/ProviderRateCard');

const ACTIVE_STATUSES = ['searching', 'accepted', 'en_route', 'arrived', 'picked_up', 'heading_to_hospital', 'reached_hospital'];
const LOCATION_FRESHNESS_MS = 5 * 60 * 1000;
const GROUP_SIZE = 5;
const MAX_ATTEMPTS = 3;

function distanceMeters(first, second) {
  const radians = value => value * Math.PI / 180;
  const latitudeDelta = radians(second.latitude - first.latitude);
  const longitudeDelta = radians(second.longitude - first.longitude);
  const a = Math.sin(latitudeDelta / 2) ** 2 + Math.cos(radians(first.latitude)) *
    Math.cos(radians(second.latitude)) * Math.sin(longitudeDelta / 2) ** 2;
  return Math.round(6371000 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)));
}

async function eligibleDriversFor(booking) {
  const freshnessCutoff = new Date(Date.now() - LOCATION_FRESHNESS_MS);
  const candidates = await Driver.find({
    verificationStatus: 'approved',
    isOnline: true,
    'serviceRegion.region': booking.pricingRegion,
    'serviceRegion.state': booking.pricingState,
    category: booking.ambulanceTier,
    providerType: booking.providerType,
    locationUpdatedAt: { $gte: freshnessCutoff }
  }).lean();
  if (!candidates.length) return [];

  const ids = candidates.map(driver => driver._id);
  const [activeDriverIds, cards] = await Promise.all([
    Booking.distinct('driverId', { driverId: { $in: ids }, status: { $in: ACTIVE_STATUSES } }),
    ProviderRateCard.find({ driverId: { $in: ids }, status: 'approved' }).lean()
  ]);
  const active = new Set(activeDriverIds.map(String));
  const cardByDriver = new Map(cards.map(card => [String(card.driverId), card]));
  const pickup = { latitude: booking.pickupLocation.latitude, longitude: booking.pickupLocation.longitude };

  return candidates.flatMap(driver => {
    const card = cardByDriver.get(String(driver._id));
    if (!card || active.has(String(driver._id))) return [];
    const verified = new Set((driver.availableFacilities || [])
      .filter(item => item.available && item.verified).map(item => item.facilityCode));
    const rates = new Map((card.facilityRates || [])
      .filter(item => item.status === 'approved').map(item => [item.facilityCode, item.approvedRatePaise]));
    const canFulfil = booking.requestedFacilities.every(item =>
      verified.has(item.facilityCode) && rates.has(item.facilityCode) && rates.get(item.facilityCode) <= item.platformMaximumPaise
    );
    if (!canFulfil) return [];
    const coordinates = driver.location?.coordinates || [];
    if (coordinates.length !== 2) return [];
    const pickupDistanceMeters = distanceMeters(
      { latitude: coordinates[1], longitude: coordinates[0] }, pickup
    );
    if (pickupDistanceMeters > driver.maximumServiceRadiusKm * 1000) return [];
    return [{ driver, card, pickupDistanceMeters, estimatedArrivalSeconds: Math.max(180, Math.round(pickupDistanceMeters / 8.33)) }];
  }).sort((a, b) => a.estimatedArrivalSeconds - b.estimatedArrivalSeconds);
}

async function dispatchBooking(io, bookingId, attempt = 0) {
  const booking = await Booking.findOne({ _id: bookingId, status: 'searching' });
  if (!booking) return;
  const eligible = await eligibleDriversFor(booking);
  const alreadyOffered = new Set((booking.offeredDriverIds || []).map(String));
  const group = eligible.filter(item => !alreadyOffered.has(String(item.driver._id))).slice(0, GROUP_SIZE);
  if (group.length) {
    const ids = group.map(item => item.driver._id);
    await Booking.updateOne({ _id: booking._id, status: 'searching' }, {
      $addToSet: { offeredDriverIds: { $each: ids } },
      $set: { dispatchAttempt: attempt + 1 }
    });
    const preview = booking.toObject();
    delete preview.patientPhoneNumber;
    group.forEach(item => io.to(`driver:${item.driver._id}`).emit('newBooking', {
      ...preview,
      estimatedPickupDistanceMeters: item.pickupDistanceMeters,
      estimatedArrivalSeconds: item.estimatedArrivalSeconds
    }));
  }
  if (attempt + 1 < MAX_ATTEMPTS) {
    const timer = setTimeout(() => dispatchBooking(io, bookingId, attempt + 1).catch(console.error), 30000);
    timer.unref();
  } else if (!group.length) {
    const unavailable = await Booking.findOneAndUpdate(
      { _id: bookingId, status: 'searching' },
      { $set: { status: 'no_ambulance_available' } },
      { new: true }
    );
    if (unavailable) io.to(`user:${unavailable.patientId}`).emit('bookingStatusUpdated', unavailable);
  }
}

module.exports = { distanceMeters, eligibleDriversFor, dispatchBooking, LOCATION_FRESHNESS_MS, ACTIVE_STATUSES };
