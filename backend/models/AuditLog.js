const mongoose = require('mongoose');

const auditLogSchema = new mongoose.Schema({
  actorId: { type: mongoose.Schema.Types.ObjectId, required: true, index: true },
  actorRole: { type: String, enum: ['admin', 'driver', 'user'], required: true },
  action: { type: String, required: true, trim: true, index: true },
  targetType: { type: String, required: true, trim: true },
  targetId: { type: String, required: true, trim: true, index: true },
  before: { type: mongoose.Schema.Types.Mixed },
  after: { type: mongoose.Schema.Types.Mixed },
  metadata: { type: mongoose.Schema.Types.Mixed },
  ipAddress: { type: String, default: '' }
}, { timestamps: true, immutable: true });

module.exports = mongoose.model('AuditLog', auditLogSchema);
