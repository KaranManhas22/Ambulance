const crypto = require('crypto');
const FareQuote = require('../models/FareQuote');
const { AMBULANCE_CATEGORIES, PROVIDER_TYPES } = require('../constants/serviceCatalog');
const {
  validateCoordinate,
  calculateRoadDistanceMeters,
  calculateDistanceFare,
  isNightHour,
  findActivePolicy,
  buildFacilitySnapshot,
  applyFareCap
} = require('../services/pricingService');

const QUOTE_LIFETIME_MINUTES = Math.max(2, Math.min(30, Number(process.env.QUOTE_LIFETIME_MINUTES) || 10));

exports.createQuote = async (req, res) => {
  try {
    const {
      region = 'Jalandhar', state = 'Punjab', ambulanceCategory, providerType,
      pickupLocation, destinationLocation, requestedFacilities = []
    } = req.body;
    if (!AMBULANCE_CATEGORIES.includes(ambulanceCategory) || !PROVIDER_TYPES.includes(providerType)) {
      return res.status(400).json({ message: 'Valid ambulance category and provider type are required' });
    }
    if (providerType === 'medical_transport' && req.body.emergency !== false) {
      return res.status(400).json({ message: 'Medical transport requires an explicit stable, non-emergency selection' });
    }

    const pickup = validateCoordinate(pickupLocation, 'pickup');
    const destination = validateCoordinate(destinationLocation, 'destination');
    const now = new Date();
    const policy = await findActivePolicy({ region, state, ambulanceCategory, providerType, now });
    const distanceMeters = calculateRoadDistanceMeters(pickup, destination, policy.distanceMultiplier);
    const distanceFarePaise = calculateDistanceFare(policy, distanceMeters);
    const facilities = buildFacilitySnapshot(policy, requestedFacilities);
    const facilityFarePaise = facilities.reduce((total, item) => total + item.estimatedChargePaise, 0);
    const nightChargePaise = isNightHour(now, policy.nightCharge, policy.timeZone) ? policy.nightCharge.flatChargePaise : 0;
    const grossFarePaise = policy.baseFarePaise + distanceFarePaise + facilityFarePaise + nightChargePaise;
    const capped = applyFareCap(policy, grossFarePaise);
    const expiresAt = new Date(now.getTime() + QUOTE_LIFETIME_MINUTES * 60 * 1000);

    const quote = await FareQuote.create({
      quoteId: crypto.randomUUID(),
      patientId: req.user._id,
      providerType,
      pricingRegion: policy.region,
      pricingState: policy.state,
      ambulanceCategory,
      pricingPolicyId: policy._id,
      pricingPolicyVersion: policy.policyVersion,
      pickupLocation: pickup,
      destinationLocation: destination,
      distanceMeters,
      baseFarePaise: policy.baseFarePaise,
      perKmRatePaise: policy.perKmFarePaise,
      includedKm: policy.includedKm,
      distanceFarePaise,
      requestedFacilities: facilities,
      facilityFarePaise,
      waitingChargePaise: 0,
      nightChargePaise,
      additionalChargePaise: 0,
      grossFarePaise,
      maximumPatientFarePaise: policy.maximumPatientFarePaise,
      ...capped,
      capSettlementRule: policy.capSettlementRule,
      subsidyProgramCode: policy.subsidyProgramCode,
      fareConditions: [
        `Distance is calculated by RESQ using pricing policy v${policy.policyVersion}.`,
        'Facilities marked “used” are charged at the provider’s approved rate, never above the displayed maximum.',
        `Waiting after ${policy.waitingCharge.includedMinutes} included minutes may be charged up to the policy maximum.`,
        'Road tolls are not included and require a documented invoice adjustment.'
      ],
      expiresAt
    });
    res.status(201).json(quote);
  } catch (error) {
    res.status(error.statusCode || 500).json({ message: error.message });
  }
};
