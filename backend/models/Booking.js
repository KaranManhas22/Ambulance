const mongoose = require('mongoose');
const { PROVIDER_TYPES, FACILITY_CODES } = require('../constants/serviceCatalog');

const bookingFacilitySchema = new mongoose.Schema({
  facilityCode: { type: String, required: true, enum: FACILITY_CODES },
  displayName: { type: String, required: true },
  available: { type: Boolean, default: false },
  verified: { type: Boolean, default: false },
  requested: { type: Boolean, default: true },
  used: { type: Boolean, default: false },
  chargeWhen: { type: String, enum: ['used', 'reserved'], default: 'used' },
  providerRatePaise: { type: Number, default: 0, min: 0 },
  platformMaximumPaise: { type: Number, required: true, min: 0 },
  lockedMaximumChargePaise: { type: Number, required: true, min: 0 },
  finalChargePaise: { type: Number, default: 0, min: 0 }
}, { _id: false });

const usedFacilitySchema = new mongoose.Schema({
  facilityCode: { type: String, required: true, enum: FACILITY_CODES },
  displayName: { type: String, required: true },
  startedAt: { type: Date, required: true },
  stoppedAt: Date,
  providerRatePaise: { type: Number, required: true, min: 0 },
  finalChargePaise: { type: Number, default: 0, min: 0 }
}, { _id: false });

const invoiceSchema = new mongoose.Schema({
  invoiceNumber: { type: String, required: true },
  issuedAt: { type: Date, required: true },
  paymentMethod: {
    type: String,
    enum: ['cash', 'upi_direct', 'unpaid', 'waived', 'subsidized'],
    required: true
  },
  baseFarePaise: { type: Number, required: true, min: 0 },
  distanceFarePaise: { type: Number, required: true, min: 0 },
  facilityFarePaise: { type: Number, required: true, min: 0 },
  waitingChargePaise: { type: Number, required: true, min: 0 },
  nightChargePaise: { type: Number, required: true, min: 0 },
  grossFarePaise: { type: Number, required: true, min: 0 },
  maximumPatientFarePaise: { type: Number, required: true, min: 0 },
  patientPayablePaise: { type: Number, required: true, min: 0 },
  subsidyPaise: { type: Number, required: true, min: 0 },
  providerContractDiscountPaise: { type: Number, required: true, min: 0 },
  providerPayoutPaise: { type: Number, required: true, min: 0 },
  currency: { type: String, enum: ['INR'], default: 'INR' }
}, { _id: false });

const bookingSchema = new mongoose.Schema({
  patientId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
  patientName: { type: String },
  patientPhoneNumber: { type: String },
  driverId: { type: mongoose.Schema.Types.ObjectId, ref: 'Driver' }, // Assigned when accepted
  driverName: { type: String },
  driverVehicle: { type: String },
  driverPhoneNumber: { type: String },
  pickupLocation: {
    latitude: { type: Number, required: true },
    longitude: { type: Number, required: true },
    address: { type: String, required: true }
  },
  destinationLocation: {
    latitude: { type: Number, required: true },
    longitude: { type: Number, required: true },
    address: { type: String, required: true }
  },
  pickupTitle: { type: String, default: 'Current Location', trim: true },
  dropOffTitle: { type: String, default: 'Destination', trim: true },
  dropOffLatitude: { type: Number, default: 0 },
  dropOffLongitude: { type: Number, default: 0 },
  ambulanceTier: { type: String, default: 'BLS', trim: true },
  providerType: { type: String, enum: PROVIDER_TYPES },
  pricingRegion: { type: String, trim: true },
  pricingState: { type: String, trim: true },
  pricingPolicyId: { type: mongoose.Schema.Types.ObjectId, ref: 'PricingPolicy' },
  pricingPolicyVersion: { type: Number, min: 1 },
  quoteId: { type: String },
  offeredDriverIds: { type: [mongoose.Schema.Types.ObjectId], ref: 'Driver', default: [] },
  dispatchAttempt: { type: Number, default: 0, min: 0 },
  distanceMeters: { type: Number, default: 0, min: 0 },
  baseFarePaise: { type: Number, default: 0, min: 0 },
  perKmRatePaise: { type: Number, default: 0, min: 0 },
  includedKm: { type: Number, default: 0, min: 0 },
  distanceFarePaise: { type: Number, default: 0, min: 0 },
  availableFacilities: { type: [bookingFacilitySchema], default: [] },
  requestedFacilities: { type: [bookingFacilitySchema], default: [] },
  usedFacilities: { type: [usedFacilitySchema], default: [] },
  facilityFarePaise: { type: Number, default: 0, min: 0 },
  waitingChargePaise: { type: Number, default: 0, min: 0 },
  nightChargePaise: { type: Number, default: 0, min: 0 },
  additionalChargePaise: { type: Number, default: 0, min: 0 },
  grossFarePaise: { type: Number, default: 0, min: 0 },
  maximumPatientFarePaise: { type: Number, default: 0, min: 0 },
  patientPayablePaise: { type: Number, default: 0, min: 0 },
  subsidyPaise: { type: Number, default: 0, min: 0 },
  providerContractDiscountPaise: { type: Number, default: 0, min: 0 },
  providerMaximumPayoutPaise: { type: Number, default: 0, min: 0 },
  providerPayoutPaise: { type: Number, default: 0, min: 0 },
  capSettlementRule: { type: String },
  subsidyProgramCode: { type: String, default: '' },
  currency: { type: String, enum: ['INR'], default: 'INR' },
  fareStatus: {
    type: String,
    enum: ['quoted', 'confirmed', 'in_progress', 'finalized', 'paid', 'disputed', 'refunded'],
    default: 'confirmed'
  },
  invoice: invoiceSchema,
  includedEquipment: { type: [String], default: [] },
  removedIncludedEquipment: { type: [String], default: [] },
  addOns: { type: [String], default: [] },
  estimatedFare: { type: Number, default: 0, min: 0 },
  routeDistanceMeters: { type: Number, default: 0, min: 0 },
  expectedTravelTimeSeconds: { type: Number, default: 0, min: 0 },
  status: { 
    type: String, 
    enum: [
      'searching', 'accepted', 'en_route', 'arrived', 'picked_up',
      'heading_to_hospital', 'reached_hospital', 'completed',
      'cancelled_by_patient', 'cancelled_by_driver', 'no_ambulance_available',
      'expired'
    ],
    default: 'searching'
  },
  emergencyType: { type: String, required: true },
  notes: { type: String, default: '' },
  acceptedAt: { type: Date },
  enRouteAt: { type: Date },
  arrivedAt: { type: Date },
  pickedUpAt: { type: Date },
  hospitalArrivalAt: { type: Date },
  completedAt: { type: Date },
  cancelledAt: { type: Date },
  cancellationReason: { type: String, default: '' },
  driverLatitude: { type: Number },
  driverLongitude: { type: Number },
  driverLocationUpdatedAt: { type: Date },
}, { timestamps: true });

bookingSchema.index({ patientId: 1, createdAt: -1 });
bookingSchema.index({ driverId: 1, createdAt: -1 });
bookingSchema.index({ status: 1, createdAt: -1 });
bookingSchema.index({ quoteId: 1 }, { unique: true, sparse: true });

module.exports = mongoose.model('Booking', bookingSchema);
