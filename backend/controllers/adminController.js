const PricingPolicy = require('../models/PricingPolicy');
const ProviderRateCard = require('../models/ProviderRateCard');
const FareDispute = require('../models/FareDispute');
const Driver = require('../models/Driver');
const Booking = require('../models/Booking');
const { DRIVER_VERIFICATION_STATUSES, FACILITY_CODES } = require('../constants/serviceCatalog');
const { findActivePolicy } = require('../services/pricingService');
const { recordAudit } = require('../services/auditService');

exports.listPricingPolicies = async (_req, res) => {
  try {
    res.json(await PricingPolicy.find().sort({ region: 1, ambulanceCategory: 1, policyVersion: -1 }));
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.createPricingPolicy = async (req, res) => {
  try {
    const policy = await PricingPolicy.create({ ...req.body, createdBy: req.user._id, updatedBy: req.user._id });
    await recordAudit(req, 'pricing_policy_created', 'PricingPolicy', policy._id, null, policy.toObject());
    res.status(201).json(policy);
  } catch (error) {
    res.status(400).json({ message: error.message });
  }
};

exports.updatePricingPolicy = async (req, res) => {
  try {
    const existing = await PricingPolicy.findById(req.params.id);
    if (!existing) return res.status(404).json({ message: 'Pricing policy not found' });
    existing.active = false;
    existing.updatedBy = req.user._id;
    await existing.save();
    const source = existing.toObject();
    delete source._id;
    delete source.createdAt;
    delete source.updatedAt;
    delete source.__v;
    const latest = await PricingPolicy.findOne({
      region: existing.region,
      state: existing.state,
      ambulanceCategory: existing.ambulanceCategory
    }).sort({ policyVersion: -1 });
    const replacement = await PricingPolicy.create({
      ...source,
      ...req.body,
      policyVersion: (latest?.policyVersion || existing.policyVersion) + 1,
      activeFrom: req.body.activeFrom || new Date(),
      active: req.body.active !== false,
      createdBy: req.user._id,
      updatedBy: req.user._id
    });
    await recordAudit(req, 'pricing_policy_version_published', 'PricingPolicy', replacement._id, source, replacement.toObject());
    res.json(replacement);
  } catch (error) {
    res.status(400).json({ message: error.message });
  }
};

exports.listPendingRateCards = async (_req, res) => {
  try {
    res.json(await ProviderRateCard.find({ status: 'pending' }).populate(
      'driverId',
      'fullName operatorName providerType category serviceRegion availableFacilities verificationStatus'
    ).sort({ submittedAt: 1 }));
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.approveRateCard = async (req, res) => {
  try {
    const card = await ProviderRateCard.findById(req.params.id);
    if (!card) return res.status(404).json({ message: 'Rate card not found' });
    const driver = await Driver.findById(card.driverId);
    if (!driver || driver.verificationStatus !== 'approved') {
      return res.status(409).json({ message: 'The driver must be approved first' });
    }
    const policy = await findActivePolicy({
      region: card.region,
      state: card.state,
      ambulanceCategory: card.ambulanceCategory,
      providerType: driver.providerType
    });
    const verifiedCodes = new Set(driver.availableFacilities
      .filter(item => item.available && item.verified)
      .map(item => item.facilityCode));
    for (const rate of card.facilityRates) {
      const maximum = policy.facilityMaximums.find(item => item.facilityCode === rate.facilityCode);
      if (!verifiedCodes.has(rate.facilityCode) || !maximum || rate.proposedRatePaise > maximum.maximumPaise) {
        return res.status(409).json({ message: `Rate or verification is invalid for ${rate.facilityCode}` });
      }
      rate.approvedRatePaise = rate.proposedRatePaise;
      rate.status = 'approved';
      rate.rejectionReason = '';
    }
    card.status = 'approved';
    card.reviewedAt = new Date();
    card.reviewedBy = req.user._id;
    card.rejectionReason = '';
    card.policyVersionReviewedAgainst = policy.policyVersion;
    await card.save();
    driver.approvedRateCard = card._id;
    await driver.save();
    await recordAudit(req, 'provider_rate_card_approved', 'ProviderRateCard', card._id, null, card.toObject());
    res.json(card);
  } catch (error) {
    res.status(error.statusCode || 500).json({ message: error.message });
  }
};

exports.rejectRateCard = async (req, res) => {
  try {
    const reason = String(req.body.reason || '').trim().slice(0, 500);
    if (!reason) return res.status(400).json({ message: 'A rejection reason is required' });
    const card = await ProviderRateCard.findById(req.params.id);
    if (!card) return res.status(404).json({ message: 'Rate card not found' });
    card.status = 'rejected';
    card.rejectionReason = reason;
    card.reviewedAt = new Date();
    card.reviewedBy = req.user._id;
    card.facilityRates.forEach(rate => {
      rate.status = 'rejected';
      rate.rejectionReason = reason;
      rate.approvedRatePaise = undefined;
    });
    await card.save();
    await Driver.findByIdAndUpdate(card.driverId, { $unset: { approvedRateCard: 1 }, isOnline: false });
    await recordAudit(req, 'provider_rate_card_rejected', 'ProviderRateCard', card._id, null, { reason });
    res.json(card);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.listDrivers = async (req, res) => {
  try {
    const filter = req.query.status ? { verificationStatus: req.query.status } : {};
    res.json(await Driver.find(filter).select('-password').sort({ createdAt: -1 }).limit(200));
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateDriverVerification = async (req, res) => {
  try {
    const { verificationStatus, notes = '', facilities = [] } = req.body;
    if (!DRIVER_VERIFICATION_STATUSES.includes(verificationStatus)) {
      return res.status(400).json({ message: 'Invalid verification status' });
    }
    if (facilities.some(item => !FACILITY_CODES.includes(item.facilityCode))) {
      return res.status(400).json({ message: 'Invalid facility code' });
    }
    const driver = await Driver.findById(req.params.id);
    if (!driver) return res.status(404).json({ message: 'Driver not found' });
    const decisions = new Map(facilities.map(item => [item.facilityCode, Boolean(item.verified)]));
    const before = driver.toObject();
    delete before.password;
    driver.availableFacilities.forEach(facility => {
      if (decisions.has(facility.facilityCode)) {
        facility.verified = decisions.get(facility.facilityCode);
        facility.verifiedAt = facility.verified ? new Date() : undefined;
        facility.verifiedBy = facility.verified ? req.user._id : undefined;
      }
    });
    driver.verificationStatus = verificationStatus;
    driver.verificationNotes = String(notes).trim().slice(0, 1000);
    driver.verifiedAt = verificationStatus === 'approved' ? new Date() : undefined;
    driver.verifiedBy = req.user._id;
    if (verificationStatus !== 'approved') driver.isOnline = false;
    await driver.save();
    await recordAudit(req, 'driver_verification_changed', 'Driver', driver._id, before, {
      verificationStatus: driver.verificationStatus,
      availableFacilities: driver.availableFacilities
    });
    const safeDriver = driver.toObject();
    delete safeDriver.password;
    res.json(safeDriver);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateVehicleAvailability = async (req, res) => {
  try {
    const driver = await Driver.findById(req.params.id);
    if (!driver) return res.status(404).json({ message: 'Driver not found' });
    if (req.body.isOnline === true) {
      if (driver.verificationStatus !== 'approved') {
        return res.status(409).json({ message: 'Unapproved drivers cannot be made available' });
      }
      const approvedCard = await ProviderRateCard.exists({ driverId: driver._id, status: 'approved' });
      if (!approvedCard) return res.status(409).json({ message: 'An approved provider rate card is required' });
      if (!driver.locationUpdatedAt || Date.now() - driver.locationUpdatedAt.getTime() > 5 * 60 * 1000) {
        return res.status(409).json({ message: 'The driver must share a fresh location before being made available' });
      }
    }
    driver.isOnline = req.body.isOnline === true;
    await driver.save();
    await recordAudit(req, 'admin_driver_availability_changed', 'Driver', driver._id, null, { isOnline: driver.isOnline });
    res.json({ _id: driver._id, isOnline: driver.isOnline });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.listFareDisputes = async (req, res) => {
  try {
    const filter = req.query.status ? { status: req.query.status } : {};
    res.json(await FareDispute.find(filter).populate('bookingId').populate('patientId', 'fullName email phoneNumber').sort({ createdAt: -1 }));
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.resolveFareDispute = async (req, res) => {
  try {
    const { status, resolution } = req.body;
    if (!['resolved', 'rejected'].includes(status) || !String(resolution || '').trim()) {
      return res.status(400).json({ message: 'Resolution text and a final status are required' });
    }
    const dispute = await FareDispute.findById(req.params.id);
    if (!dispute) return res.status(404).json({ message: 'Fare dispute not found' });
    dispute.status = status;
    dispute.resolution = String(resolution).trim().slice(0, 2000);
    dispute.resolvedBy = req.user._id;
    dispute.resolvedAt = new Date();
    await dispute.save();
    await recordAudit(req, 'fare_dispute_resolved', 'FareDispute', dispute._id, null, { status, resolution: dispute.resolution });
    res.json(dispute);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.getAnalytics = async (_req, res) => {
  try {
    const [bookingStatuses, fareTotals, driverStatuses] = await Promise.all([
      Booking.aggregate([{ $group: { _id: '$status', count: { $sum: 1 } } }]),
      Booking.aggregate([{ $match: { fareStatus: { $in: ['finalized', 'paid'] } } }, {
        $group: {
          _id: null,
          grossFarePaise: { $sum: '$grossFarePaise' },
          patientPayablePaise: { $sum: '$patientPayablePaise' },
          subsidyPaise: { $sum: '$subsidyPaise' }
        }
      }]),
      Driver.aggregate([{ $group: { _id: '$verificationStatus', count: { $sum: 1 } } }])
    ]);
    res.json({ bookingStatuses, fareTotals: fareTotals[0] || {}, driverStatuses });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
