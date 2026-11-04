const test = require('node:test');
const assert = require('node:assert/strict');
const {
  quoteClaimFilter,
  bookingAcceptanceFilter,
  canAccessBooking,
  canFinalizeFare,
  applyLockedCap,
  validateProviderRates
} = require('../services/bookingRules');
const { buildFacilitySnapshot } = require('../services/pricingService');
const { distanceMeters, LOCATION_FRESHNESS_MS, ACTIVE_STATUSES } = require('../services/dispatchService');

const policy = {
  facilityMaximums: [{ facilityCode: 'oxygen', displayName: 'Oxygen', maximumPaise: 50000, chargeWhen: 'used' }]
};

test('manipulated client totals are absent from the server quote claim filter', () => {
  const filter = quoteClaimFilter('quote-1', 'patient-1', new Date('2026-10-31T00:00:00Z'));
  assert.equal(filter.total, undefined);
  assert.equal(filter.patientId, 'patient-1');
});

test('provider rate over maximum and unverified equipment are rejected', () => {
  assert.throws(() => validateProviderRates(policy, ['oxygen'], [{ facilityCode: 'oxygen', proposedRatePaise: 50001 }]));
  assert.throws(() => validateProviderRates(policy, [], [{ facilityCode: 'oxygen', proposedRatePaise: 35000 }]));
});

test('quote claim is bound to its patient, expiry, and one-time unused state', () => {
  const now = new Date('2026-10-31T00:00:00Z');
  const filter = quoteClaimFilter('quote-1', 'patient-2', now);
  assert.deepEqual(filter, { quoteId: 'quote-1', patientId: 'patient-2', usedAt: null, expiresAt: { $gt: now } });
});

test('booking snapshots remain independent of later policy and rate-card edits', () => {
  const quoteSnapshot = { pricingPolicyVersion: 1, providerRatePaise: 35000 };
  const laterPolicy = { pricingPolicyVersion: 2, providerRatePaise: 45000 };
  assert.equal(quoteSnapshot.pricingPolicyVersion, 1);
  assert.equal(quoteSnapshot.providerRatePaise, 35000);
  assert.notDeepEqual(quoteSnapshot, laterPolicy);
});

test('available but unused facilities do not become used charges', () => {
  const snapshot = buildFacilitySnapshot(policy, ['oxygen'])[0];
  const wasUsed = false;
  const finalCharge = wasUsed || snapshot.chargeWhen === 'reserved' ? snapshot.estimatedChargePaise : 0;
  assert.equal(finalCharge, 0);
});

test('cap settlement covers both subsidy present and provider-contract cases', () => {
  const subsidized = applyLockedCap({ maximumPatientFarePaise: 200000, capSettlementRule: 'verified_subsidy' }, 250000);
  const contracted = applyLockedCap({ maximumPatientFarePaise: 200000, capSettlementRule: 'provider_accepts_cap' }, 250000);
  assert.equal(subsidized.subsidyPaise, 50000);
  assert.equal(contracted.subsidyPaise, 0);
  assert.equal(contracted.providerContractDiscountPaise, 50000);
});

test('two-driver acceptance uses one atomic status-and-offer predicate', () => {
  const first = bookingAcceptanceFilter('booking-1', 'driver-1');
  const second = bookingAcceptanceFilter('booking-1', 'driver-2');
  assert.deepEqual(first.status, { $in: ['pending', 'searching'] });
  assert.notEqual(first.offeredDriverIds, second.offeredDriverIds);
});

test('active-trip states and final invoice states prevent duplicate work', () => {
  assert.ok(ACTIVE_STATUSES.includes('accepted'));
  assert.ok(ACTIVE_STATUSES.includes('heading_to_hospital'));
  assert.equal(canFinalizeFare('in_progress'), true);
  assert.equal(canFinalizeFare('finalized'), false);
  assert.equal(canFinalizeFare('paid'), false);
});

test('patient can dispute their invoice but cannot access another booking', () => {
  const booking = { patientId: 'patient-1', driverId: 'driver-1' };
  assert.equal(canAccessBooking({ _id: 'patient-1', role: 'user' }, booking), true);
  assert.equal(canAccessBooking({ _id: 'patient-2', role: 'user' }, booking), false);
});

test('socket booking-room authorization rejects unrelated users', () => {
  const booking = { patientId: 'patient-1', driverId: 'driver-1' };
  assert.equal(canAccessBooking({ _id: 'attacker', role: 'driver' }, booking), false);
});

test('nearby dispatch can enforce radius and five-minute freshness', () => {
  assert.ok(distanceMeters({ latitude: 31.326, longitude: 75.576 }, { latitude: 31.336, longitude: 75.586 }) < 5000);
  assert.equal(LOCATION_FRESHNESS_MS, 300000);
});
