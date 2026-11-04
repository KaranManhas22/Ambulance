const test = require('node:test');
const assert = require('node:assert/strict');
const {
  validateCoordinate,
  calculateRoadDistanceMeters,
  calculateDistanceFare,
  isNightHour,
  buildFacilitySnapshot,
  applyFareCap
} = require('../services/pricingService');

const policy = {
  includedKm: 5,
  perKmFarePaise: 600,
  distanceBands: [
    { upToKm: 20, perKmFarePaise: 800 },
    { upToKm: 10, perKmFarePaise: 1000 }
  ],
  maximumPatientFarePaise: 200000,
  capSettlementRule: 'provider_accepts_cap',
  facilityMaximums: [
    {
      facilityCode: 'oxygen',
      displayName: 'Oxygen',
      maximumPaise: 50000,
      chargeWhen: 'used',
      reservationChargePaise: 0
    },
    {
      facilityCode: 'paramedic',
      displayName: 'Paramedic',
      maximumPaise: 120000,
      chargeWhen: 'reserved',
      reservationChargePaise: 30000
    }
  ]
};

test('coordinates are validated and road distance is server-derived', () => {
  const pickup = validateCoordinate({ latitude: 31.326, longitude: 75.576, address: 'Jalandhar' }, 'pickup');
  const destination = validateCoordinate({ latitude: 31.336, longitude: 75.586, address: 'Hospital' }, 'destination');
  const distance = calculateRoadDistanceMeters(pickup, destination, 1.25);
  assert.ok(distance > 1500 && distance < 2500);
  assert.throws(() => validateCoordinate({ latitude: 95, longitude: 75, address: 'Invalid' }, 'pickup'));
});

test('distance bands and included kilometres use integer paise', () => {
  assert.equal(calculateDistanceFare(policy, 25000), 16000);
  assert.equal(calculateDistanceFare(policy, 3000), 0);
});

test('night hours are evaluated in the pricing policy timezone', () => {
  // 18:00 UTC is 23:30 in Punjab and must receive the configured night charge.
  assert.equal(isNightHour(new Date('2026-10-31T18:00:00.000Z'), { startHour: 22, endHour: 6 }, 'Asia/Kolkata'), true);
  assert.equal(isNightHour(new Date('2026-10-31T08:00:00.000Z'), { startHour: 22, endHour: 6 }, 'Asia/Kolkata'), false);
});

test('facility snapshots deduplicate requests and lock worst-case maximums', () => {
  const facilities = buildFacilitySnapshot(policy, ['oxygen', 'paramedic', 'oxygen']);
  assert.equal(facilities.length, 2);
  assert.equal(facilities[1].estimatedChargePaise, 120000);
  assert.throws(() => buildFacilitySnapshot(policy, ['unsupported_facility']));
});

test('fare caps distinguish provider discounts, subsidies, and unavailable trips', () => {
  assert.deepEqual(applyFareCap(policy, 250000), {
    patientPayablePaise: 200000,
    subsidyPaise: 0,
    providerContractDiscountPaise: 50000,
    providerMaximumPayoutPaise: 200000
  });
  assert.equal(applyFareCap({ ...policy, capSettlementRule: 'verified_subsidy' }, 250000).subsidyPaise, 50000);
  assert.throws(
    () => applyFareCap({ ...policy, capSettlementRule: 'do_not_offer' }, 250000),
    error => error.statusCode === 422
  );
});
