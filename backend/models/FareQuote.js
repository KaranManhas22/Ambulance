const mongoose = require('mongoose');
const { AMBULANCE_CATEGORIES, PROVIDER_TYPES, FACILITY_CODES } = require('../constants/serviceCatalog');

const quoteFacilitySchema = new mongoose.Schema({
  facilityCode: { type: String, required: true, enum: FACILITY_CODES },
  displayName: { type: String, required: true },
  platformMaximumPaise: { type: Number, required: true, min: 0 },
  estimatedChargePaise: { type: Number, required: true, min: 0 },
  chargeWhen: { type: String, enum: ['used', 'reserved'], default: 'used' }
}, { _id: false });

const quoteLocationSchema = new mongoose.Schema({
  latitude: { type: Number, required: true },
  longitude: { type: Number, required: true },
  address: { type: String, required: true, trim: true }
}, { _id: false });

const fareQuoteSchema = new mongoose.Schema({
  quoteId: { type: String, required: true, unique: true, index: true },
  patientId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  providerType: { type: String, required: true, enum: PROVIDER_TYPES },
  pricingRegion: { type: String, required: true },
  pricingState: { type: String, required: true },
  ambulanceCategory: { type: String, required: true, enum: AMBULANCE_CATEGORIES },
  pricingPolicyId: { type: mongoose.Schema.Types.ObjectId, ref: 'PricingPolicy', required: true },
  pricingPolicyVersion: { type: Number, required: true },
  pickupLocation: { type: quoteLocationSchema, required: true },
  destinationLocation: { type: quoteLocationSchema, required: true },
  distanceMeters: { type: Number, required: true, min: 0 },
  baseFarePaise: { type: Number, required: true, min: 0 },
  perKmRatePaise: { type: Number, required: true, min: 0 },
  includedKm: { type: Number, required: true, min: 0 },
  distanceFarePaise: { type: Number, required: true, min: 0 },
  requestedFacilities: { type: [quoteFacilitySchema], default: [] },
  facilityFarePaise: { type: Number, required: true, min: 0 },
  waitingChargePaise: { type: Number, default: 0, min: 0 },
  nightChargePaise: { type: Number, default: 0, min: 0 },
  additionalChargePaise: { type: Number, default: 0, min: 0 },
  grossFarePaise: { type: Number, required: true, min: 0 },
  maximumPatientFarePaise: { type: Number, required: true, min: 0 },
  patientPayablePaise: { type: Number, required: true, min: 0 },
  subsidyPaise: { type: Number, default: 0, min: 0 },
  providerContractDiscountPaise: { type: Number, default: 0, min: 0 },
  providerMaximumPayoutPaise: { type: Number, required: true, min: 0 },
  capSettlementRule: { type: String, required: true },
  subsidyProgramCode: { type: String, default: '' },
  fareConditions: { type: [String], default: [] },
  currency: { type: String, enum: ['INR'], default: 'INR' },
  expiresAt: { type: Date, required: true },
  usedAt: Date,
  bookingId: { type: mongoose.Schema.Types.ObjectId, ref: 'Booking' }
}, { timestamps: true });

fareQuoteSchema.index({ expiresAt: 1 }, { expireAfterSeconds: 86400 });

module.exports = mongoose.model('FareQuote', fareQuoteSchema);
