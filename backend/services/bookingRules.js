function quoteClaimFilter(quoteId, patientId, now = new Date()) {
  return { quoteId, patientId, usedAt: null, expiresAt: { $gt: now } };
}

function bookingAcceptanceFilter(bookingId, driverId) {
  return { _id: bookingId, status: { $in: ['pending', 'searching'] }, offeredDriverIds: driverId };
}

function canAccessBooking(user, booking) {
  if (user.role === 'admin') return true;
  const userId = String(user._id);
  return String(booking.patientId) === userId || String(booking.driverId || '') === userId;
}

function canFinalizeFare(fareStatus) {
  return !['finalized', 'paid', 'disputed', 'refunded'].includes(fareStatus);
}

function applyLockedCap(booking, grossFarePaise) {
  const cap = booking.maximumPatientFarePaise;
  if (grossFarePaise <= cap) {
    return { patientPayablePaise: grossFarePaise, subsidyPaise: 0, providerContractDiscountPaise: 0, providerPayoutPaise: grossFarePaise };
  }
  const difference = grossFarePaise - cap;
  if (booking.capSettlementRule === 'verified_subsidy') {
    return { patientPayablePaise: cap, subsidyPaise: difference, providerContractDiscountPaise: 0, providerPayoutPaise: grossFarePaise };
  }
  return { patientPayablePaise: cap, subsidyPaise: 0, providerContractDiscountPaise: difference, providerPayoutPaise: cap };
}

function validateProviderRates(policy, verifiedFacilityCodes, proposedRates) {
  const verified = new Set(verifiedFacilityCodes);
  return proposedRates.map(rate => {
    const maximum = policy.facilityMaximums.find(item => item.facilityCode === rate.facilityCode);
    const amount = Number(rate.proposedRatePaise);
    if (!verified.has(rate.facilityCode)) {
      const error = new Error(`Facility ${rate.facilityCode} has not been verified for this provider`);
      error.statusCode = 400;
      throw error;
    }
    if (!Number.isSafeInteger(amount) || amount < 0 || !maximum || amount > maximum.maximumPaise) {
      const error = new Error(`Rate for ${rate.facilityCode} exceeds the RESQ maximum or is invalid`);
      error.statusCode = 400;
      throw error;
    }
    return { facilityCode: rate.facilityCode, proposedRatePaise: amount, status: 'pending' };
  });
}

module.exports = {
  quoteClaimFilter,
  bookingAcceptanceFilter,
  canAccessBooking,
  canFinalizeFare,
  applyLockedCap,
  validateProviderRates
};
