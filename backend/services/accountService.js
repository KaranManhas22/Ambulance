const Admin = require('../models/Admin');
const Driver = require('../models/Driver');
const User = require('../models/User');

function normalizeEmail(value) {
  if (typeof value !== 'string') return '';
  return value.trim().toLowerCase();
}

function emailFilter(value) {
  // Existing patient/driver records may predate email normalization.
  const escaped = normalizeEmail(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  return { email: new RegExp(`^${escaped}$`, 'i') };
}

async function emailIsRegistered(email) {
  const filter = emailFilter(email);
  const matches = await Promise.all([Admin.exists(filter), Driver.exists(filter), User.exists(filter)]);
  return matches.some(Boolean);
}

function validateAdminInput({ fullName, email, password, phoneNumber = '' }) {
  const name = typeof fullName === 'string' ? fullName.trim() : '';
  const normalizedEmail = normalizeEmail(email);
  if (!name || name.length > 120) throw new Error('Enter an administrator name of 1–120 characters.');
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail) || normalizedEmail.length > 254) {
    throw new Error('Enter a valid administrator email address.');
  }
  if (typeof password !== 'string' || password.trim().length < 12 || Buffer.byteLength(password, 'utf8') > 72) {
    throw new Error('Use a password of at least 12 characters and no more than 72 UTF-8 bytes.');
  }
  if (typeof phoneNumber !== 'string' || phoneNumber.trim().length > 40) throw new Error('Enter a valid phone number.');
  return { fullName: name, email: normalizedEmail, password, phoneNumber: phoneNumber.trim() };
}

async function createAdmin(input) {
  const details = validateAdminInput(input);
  if (await emailIsRegistered(details.email)) {
    throw new Error('This email already belongs to an account. Use a separate administrator email.');
  }
  // Never upsert: running setup again must not reset or elevate an existing account.
  const admin = await Admin.create(details);
  return { _id: admin.id, fullName: admin.fullName, email: admin.email, role: admin.role };
}

module.exports = { normalizeEmail, emailFilter, emailIsRegistered, validateAdminInput, createAdmin };
