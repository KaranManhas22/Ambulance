const mongoose = require('mongoose');

const fareDisputeSchema = new mongoose.Schema({
  bookingId: { type: mongoose.Schema.Types.ObjectId, ref: 'Booking', required: true, index: true },
  patientId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  reasonCode: {
    type: String,
    enum: ['incorrect_distance', 'facility_not_used', 'unexpected_charge', 'payment_issue', 'other'],
    required: true
  },
  details: { type: String, required: true, trim: true, maxlength: 1000 },
  status: { type: String, enum: ['open', 'under_review', 'resolved', 'rejected'], default: 'open' },
  resolution: { type: String, default: '', trim: true, maxlength: 2000 },
  resolvedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'Admin' },
  resolvedAt: Date
}, { timestamps: true });

fareDisputeSchema.index({ bookingId: 1, patientId: 1, status: 1 });

module.exports = mongoose.model('FareDispute', fareDisputeSchema);
