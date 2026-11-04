const PricingPolicy = require('../models/PricingPolicy');
const { FACILITY_CODES } = require('../constants/serviceCatalog');

const toRadians = degrees => degrees * Math.PI / 180;

function validateCoordinate(location, label) {
  const latitude = Number(location?.latitude);
  const longitude = Number(location?.longitude);
  if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
      !Number.isFinite(longitude) || longitude < -180 || longitude > 180 ||
      !String(location?.address || '').trim()) {
    const error = new Error(`Valid ${label} coordinates and address are required`);
    error.statusCode = 400;
    throw error;
  }
  return { latitude, longitude, address: String(location.address).trim().slice(0, 300) };
}

function calculateRoadDistanceMeters(pickup, destination, multiplier) {
  const earthRadiusMeters = 6371000;
  const latitudeDelta = toRadians(destination.latitude - pickup.latitude);
  const longitudeDelta = toRadians(destination.longitude - pickup.longitude);
  const a = Math.sin(latitudeDelta / 2) ** 2 +
    Math.cos(toRadians(pickup.latitude)) * Math.cos(toRadians(destination.latitude)) *
    Math.sin(longitudeDelta / 2) ** 2;
  const straightLineMeters = earthRadiusMeters * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Math.round(straightLineMeters * multiplier);
}

function calculateDistanceFare(policy, distanceMeters) {
  const totalKm = distanceMeters / 1000;
  let cursorKm = Math.min(totalKm, policy.includedKm);
  let charge = 0;
  const sortedBands = [...policy.distanceBands].sort((a, b) => a.upToKm - b.upToKm);

  for (const band of sortedBands) {
    if (cursorKm >= totalKm) break;
    const endKm = Math.min(totalKm, band.upToKm);
    const bandKm = Math.max(0, endKm - cursorKm);
    charge += bandKm * band.perKmFarePaise;
    cursorKm = endKm;
  }
  if (cursorKm < totalKm) charge += (totalKm - cursorKm) * policy.perKmFarePaise;
  return Math.ceil(charge);
}

function isNightHour(date, nightCharge, timeZone = 'Asia/Kolkata') {
  const hour = Number(new Intl.DateTimeFormat('en-GB', {
    hour: '2-digit',
    hourCycle: 'h23',
    timeZone
  }).format(date));
  if (nightCharge.startHour === nightCharge.endHour) return false;
  return nightCharge.startHour > nightCharge.endHour
    ? hour >= nightCharge.startHour || hour < nightCharge.endHour
    : hour >= nightCharge.startHour && hour < nightCharge.endHour;
}

async function findActivePolicy({ region, state, ambulanceCategory, providerType, now = new Date() }) {
  const policy = await PricingPolicy.findOne({
    region: new RegExp(`^${escapeRegExp(region)}$`, 'i'),
    state: new RegExp(`^${escapeRegExp(state)}$`, 'i'),
    ambulanceCategory,
    providerTypes: providerType,
    active: true,
    activeFrom: { $lte: now }
  }).sort({ policyVersion: -1 });
  if (!policy) {
    const error = new Error('No active pricing policy is available for this service selection');
    error.statusCode = 404;
    throw error;
  }
  return policy;
}

function escapeRegExp(value) {
  return String(value || '').replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function buildFacilitySnapshot(policy, requestedFacilityCodes) {
  const uniqueCodes = [...new Set(requestedFacilityCodes || [])];
  if (uniqueCodes.some(code => !FACILITY_CODES.includes(code))) {
    const error = new Error('One or more requested facilities are not supported');
    error.statusCode = 400;
    throw error;
  }
  return uniqueCodes.map(code => {
    const maximum = policy.facilityMaximums.find(item => item.facilityCode === code);
    if (!maximum) {
      const error = new Error(`Facility ${code} is not priced for this region and category`);
      error.statusCode = 400;
      throw error;
    }
    return {
      facilityCode: code,
      displayName: maximum.displayName,
      platformMaximumPaise: maximum.maximumPaise,
      // A quote reserves the worst-case approved charge. Finalization can reduce
      // this to the provider's locked rate, but can never increase it.
      estimatedChargePaise: maximum.maximumPaise,
      chargeWhen: maximum.chargeWhen
    };
  });
}

function applyFareCap(policy, grossFarePaise) {
  const cap = policy.maximumPatientFarePaise;
  if (grossFarePaise <= cap) {
    return {
      patientPayablePaise: grossFarePaise,
      subsidyPaise: 0,
      providerContractDiscountPaise: 0,
      providerMaximumPayoutPaise: grossFarePaise
    };
  }
  const difference = grossFarePaise - cap;
  if (policy.capSettlementRule === 'verified_subsidy') {
    return {
      patientPayablePaise: cap,
      subsidyPaise: difference,
      providerContractDiscountPaise: 0,
      providerMaximumPayoutPaise: grossFarePaise
    };
  }
  if (policy.capSettlementRule === 'provider_accepts_cap') {
    return {
      patientPayablePaise: cap,
      subsidyPaise: 0,
      providerContractDiscountPaise: difference,
      providerMaximumPayoutPaise: cap
    };
  }
  const error = new Error('No provider can be offered this trip under the current fare cap');
  error.statusCode = 422;
  throw error;
}

module.exports = {
  validateCoordinate,
  calculateRoadDistanceMeters,
  calculateDistanceFare,
  isNightHour,
  findActivePolicy,
  buildFacilitySnapshot,
  applyFareCap
};
