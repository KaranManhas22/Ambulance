const mongoose = require('mongoose');
const { AMBULANCE_CATEGORIES, PROVIDER_TYPES, FACILITY_CODES } = require('../constants/serviceCatalog');

const distanceBandSchema = new mongoose.Schema({
  upToKm: { type: Number, required: true, min: 0 },
  perKmFarePaise: { type: Number, required: true, min: 0 }
}, { _id: false });

const facilityMaximumSchema = new mongoose.Schema({
  facilityCode: { type: String, required: true, enum: FACILITY_CODES },
  displayName: { type: String, required: true, trim: true },
  maximumPaise: { type: Number, required: true, min: 0 },
  chargeWhen: { type: String, enum: ['used', 'reserved'], default: 'used' },
  reservationChargePaise: { type: Number, default: 0, min: 0 }
}, { _id: false });

const pricingPolicySchema = new mongoose.Schema({
  region: { type: String, required: true, trim: true, index: true },
  state: { type: String, required: true, trim: true },
  timeZone: { type: String, required: true, default: 'Asia/Kolkata', trim: true },
  ambulanceCategory: { type: String, required: true, enum: AMBULANCE_CATEGORIES },
  providerTypes: { type: [String], enum: PROVIDER_TYPES, default: PROVIDER_TYPES },
  baseFarePaise: { type: Number, required: true, min: 0 },
  perKmFarePaise: { type: Number, required: true, min: 0 },
  includedKm: { type: Number, required: true, min: 0 },
  distanceBands: { type: [distanceBandSchema], default: [] },
  distanceMultiplier: { type: Number, default: 1.25, min: 1, max: 3 },
  maximumPatientFarePaise: { type: Number, required: true, min: 0 },
  waitingCharge: {
    includedMinutes: { type: Number, default: 10, min: 0 },
    perMinutePaise: { type: Number, default: 0, min: 0 },
    maximumPaise: { type: Number, default: 0, min: 0 }
  },
  nightCharge: {
    startHour: { type: Number, default: 22, min: 0, max: 23 },
    endHour: { type: Number, default: 6, min: 0, max: 23 },
    flatChargePaise: { type: Number, default: 0, min: 0 }
  },
  facilityMaximums: { type: [facilityMaximumSchema], default: [] },
  capSettlementRule: {
    type: String,
    enum: ['provider_accepts_cap', 'verified_subsidy', 'do_not_offer'],
    default: 'provider_accepts_cap'
  },
  subsidyProgramCode: { type: String, default: '', trim: true },
  policyVersion: { type: Number, required: true, min: 1 },
  activeFrom: { type: Date, required: true },
  active: { type: Boolean, default: true },
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: 'Admin' },
  updatedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'Admin' },
  currency: { type: String, enum: ['INR'], default: 'INR' }
}, { timestamps: true });

pricingPolicySchema.index(
  { region: 1, state: 1, ambulanceCategory: 1, policyVersion: 1 },
  { unique: true }
);

module.exports = mongoose.model('PricingPolicy', pricingPolicySchema);
