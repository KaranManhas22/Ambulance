const Driver = require('../models/Driver');
const ProviderRateCard = require('../models/ProviderRateCard');
const { findActivePolicy } = require('../services/pricingService');
const { recordAudit } = require('../services/auditService');
const { validateProviderRates } = require('../services/bookingRules');

function coordinatesFrom(body) {
  const latitude = Number(body.latitude);
  const longitude = Number(body.longitude);
  if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 ||
      !Number.isFinite(longitude) || longitude < -180 || longitude > 180) return null;
  return { latitude, longitude };
}

exports.getRateCard = async (req, res) => {
  try {
    const driver = req.user;
    const card = await ProviderRateCard.findOne({ driverId: driver._id });
    const policy = await findActivePolicy({
      region: driver.serviceRegion.region,
      state: driver.serviceRegion.state,
      ambulanceCategory: driver.category,
      providerType: driver.providerType
    });
    const verifiedFacilities = driver.availableFacilities
      .filter(facility => facility.available && facility.verified)
      .map(facility => {
        const maximum = policy.facilityMaximums.find(item => item.facilityCode === facility.facilityCode);
        const rate = card?.facilityRates.find(item => item.facilityCode === facility.facilityCode);
        return {
          facilityCode: facility.facilityCode,
          verified: true,
          platformMaximumPaise: maximum?.maximumPaise ?? 0,
          proposedRatePaise: rate?.proposedRatePaise ?? 0,
          approvedRatePaise: rate?.approvedRatePaise ?? null,
          status: rate?.status ?? 'pending',
          rejectionReason: rate?.rejectionReason ?? ''
        };
      });
    res.json({
      status: card?.status ?? 'draft',
      submittedAt: card?.submittedAt ?? null,
      rejectionReason: card?.rejectionReason ?? '',
      policyVersion: policy.policyVersion,
      verifiedFacilities
    });
  } catch (error) {
    res.status(error.statusCode || 500).json({ message: error.message });
  }
};

exports.updateRateCard = async (req, res) => {
  try {
    const driver = req.user;
    if (driver.verificationStatus !== 'approved') {
      return res.status(403).json({ message: 'Driver verification must be approved before submitting rates' });
    }
    const proposedRates = Array.isArray(req.body.facilityRates) ? req.body.facilityRates : [];
    const policy = await findActivePolicy({
      region: driver.serviceRegion.region,
      state: driver.serviceRegion.state,
      ambulanceCategory: driver.category,
      providerType: driver.providerType
    });
    const verifiedCodes = driver.availableFacilities
      .filter(facility => facility.available && facility.verified)
      .map(facility => facility.facilityCode);
    const normalized = validateProviderRates(policy, verifiedCodes, proposedRates);
    const card = await ProviderRateCard.findOneAndUpdate(
      { driverId: driver._id },
      {
        $set: {
          region: driver.serviceRegion.region,
          state: driver.serviceRegion.state,
          ambulanceCategory: driver.category,
          facilityRates: normalized,
          status: 'pending',
          submittedAt: new Date(),
          reviewedAt: null,
          reviewedBy: null,
          rejectionReason: ''
        }
      },
      { new: true, upsert: true, runValidators: true }
    );
    await recordAudit(req, 'provider_rate_card_submitted', 'ProviderRateCard', card._id, null, card.toObject());
    res.json(card);
  } catch (error) {
    res.status(error.statusCode || 500).json({ message: error.message });
  }
};

exports.updateAvailability = async (req, res) => {
  try {
    const isOnline = req.body.isOnline === true;
    if (isOnline && req.user.verificationStatus !== 'approved') {
      return res.status(403).json({ message: 'Only approved drivers can go online' });
    }
    if (isOnline) {
      const approvedCard = await ProviderRateCard.exists({ driverId: req.user._id, status: 'approved' });
      if (!approvedCard) return res.status(403).json({ message: 'An approved provider rate card is required' });
      const coordinates = coordinatesFrom(req.body);
      if (!coordinates) return res.status(400).json({ message: 'A current driver location is required to go online' });
      req.user.location = { type: 'Point', coordinates: [coordinates.longitude, coordinates.latitude] };
      req.user.locationUpdatedAt = new Date();
    }
    req.user.isOnline = isOnline;
    const driver = await req.user.save();
    await recordAudit(req, 'driver_availability_changed', 'Driver', driver._id, null, { isOnline });
    res.json({ isOnline: driver.isOnline, verificationStatus: driver.verificationStatus });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateLocation = async (req, res) => {
  try {
    const coordinates = coordinatesFrom(req.body);
    if (!coordinates) return res.status(400).json({ message: 'Valid latitude and longitude are required' });
    const driver = await Driver.findByIdAndUpdate(req.user._id, {
      location: { type: 'Point', coordinates: [coordinates.longitude, coordinates.latitude] },
      locationUpdatedAt: new Date()
    }, { new: true });
    res.json({ locationUpdatedAt: driver.locationUpdatedAt });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
