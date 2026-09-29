const mongoose = require('mongoose');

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

module.exports = mongoose.model('Booking', bookingSchema);
