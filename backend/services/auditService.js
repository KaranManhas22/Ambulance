const AuditLog = require('../models/AuditLog');

async function recordAudit(req, action, targetType, targetId, before, after, metadata = {}) {
  await AuditLog.create({
    actorId: req.user._id,
    actorRole: req.user.role,
    action,
    targetType,
    targetId: String(targetId),
    before,
    after,
    metadata,
    ipAddress: req.ip || ''
  });
}

module.exports = { recordAudit };
