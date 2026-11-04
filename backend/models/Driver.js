const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
const {
  AMBULANCE_CATEGORIES,
  PROVIDER_TYPES,
  DRIVER_VERIFICATION_STATUSES,
  FACILITY_CODES
} = require('../constants/serviceCatalog');

const availableFacilitySchema = new mongoose.Schema({
  facilityCode: { type: String, required: true, enum: FACILITY_CODES },
  available: { type: Boolean, default: true },
  verified: { type: Boolean, default: false },
  verifiedAt: Date,
  verifiedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'Admin' },
  evidenceUrls: { type: [String], default: [] }
}, { _id: false });

const medicalStaffSchema = new mongoose.Schema({
  fullName: { type: String, required: true, trim: true },
  role: { type: String, required: true, trim: true },
  registrationNumber: { type: String, default: '', trim: true },
  documentUrl: { type: String, default: '', trim: true }
}, { _id: false });

const driverSchema = new mongoose.Schema({
  fullName: { type: String, required: true },
  email: { type: String, required: true, unique: true },
  phoneNumber: { type: String, required: true },
  password: { type: String, required: true, select: false },
  licenseNumber: { type: String, required: true },
  experienceYears: { type: Number, required: true },
  vehicleRegistration: { type: String, required: true },
  category: { type: String, required: true, enum: AMBULANCE_CATEGORIES },
  providerType: { type: String, required: true, enum: PROVIDER_TYPES },
  operatorName: { type: String, required: true, trim: true },
  serviceRegion: {
    region: { type: String, required: true, trim: true },
    state: { type: String, required: true, trim: true }
  },
  vehicleCategory: { type: String, required: true, trim: true },
  vehicleRegistrationDocumentUrls: { type: [String], default: [] },
  insurance: {
    policyNumber: { type: String, default: '', trim: true },
    provider: { type: String, default: '', trim: true },
    expiresAt: Date,
    documentUrl: { type: String, default: '', trim: true }
  },
  equipmentPhotographUrls: { type: [String], default: [] },
  medicalStaffDetails: { type: [medicalStaffSchema], default: [] },
  availableFacilities: { type: [availableFacilitySchema], default: [] },
  verificationStatus: {
    type: String,
    enum: DRIVER_VERIFICATION_STATUSES,
    default: 'pending_verification',
    index: true
  },
  verificationNotes: { type: String, default: '', trim: true },
  verifiedAt: Date,
  verifiedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'Admin' },
  approvedRateCard: { type: mongoose.Schema.Types.ObjectId, ref: 'ProviderRateCard' },
  maximumServiceRadiusKm: { type: Number, required: true, min: 1, max: 500 },
  // Retained temporarily for decoding older records. New code uses availableFacilities.
  equipment: { type: [String], default: [] },
  isOnline: { type: Boolean, default: false },
  location: {
    type: { type: String, enum: ['Point'], default: 'Point' },
    coordinates: { type: [Number], default: [0, 0] } // [longitude, latitude]
  },
  locationUpdatedAt: Date,
  role: { type: String, default: 'driver' },
}, { timestamps: true });

driverSchema.index({ location: '2dsphere' });
driverSchema.index({ verificationStatus: 1, isOnline: 1, 'serviceRegion.region': 1, category: 1 });

// Hash password before saving
driverSchema.pre('save', async function () {
  if (!this.isModified('password')) return;
  const salt = await bcrypt.genSalt(10);
  this.password = await bcrypt.hash(this.password, salt);
});

// Compare password method
driverSchema.methods.matchPassword = async function (enteredPassword) {
  return await bcrypt.compare(enteredPassword, this.password);
};

module.exports = mongoose.model('Driver', driverSchema);
