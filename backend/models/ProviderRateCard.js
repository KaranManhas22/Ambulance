const mongoose = require('mongoose');
const { AMBULANCE_CATEGORIES, FACILITY_CODES } = require('../constants/serviceCatalog');

const providerFacilityRateSchema = new mongoose.Schema({
  facilityCode: { type: String, required: true, enum: FACILITY_CODES },
  proposedRatePaise: { type: Number, required: true, min: 0 },
  approvedRatePaise: { type: Number, min: 0 },
  status: { type: String, enum: ['pending', 'approved', 'rejected'], default: 'pending' },
  rejectionReason: { type: String, default: '', trim: true }
}, { _id: false });

const providerRateCardSchema = new mongoose.Schema({
  driverId: { type: mongoose.Schema.Types.ObjectId, ref: 'Driver', required: true },
  region: { type: String, required: true, trim: true },
  state: { type: String, required: true, trim: true },
  ambulanceCategory: { type: String, required: true, enum: AMBULANCE_CATEGORIES },
  facilityRates: { type: [providerFacilityRateSchema], default: [] },
  status: { type: String, enum: ['draft', 'pending', 'approved', 'rejected'], default: 'draft' },
  submittedAt: Date,
  reviewedAt: Date,
  reviewedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'Admin' },
  rejectionReason: { type: String, default: '', trim: true },
  policyVersionReviewedAgainst: Number
}, { timestamps: true });

providerRateCardSchema.index({ driverId: 1 }, { unique: true });

module.exports = mongoose.model('ProviderRateCard', providerRateCardSchema);
