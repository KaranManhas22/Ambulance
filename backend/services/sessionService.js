const jwt = require('jsonwebtoken');
const Admin = require('../models/Admin');
const Driver = require('../models/Driver');
const User = require('../models/User');

async function authenticateToken(token) {
  const decoded = jwt.verify(token, process.env.JWT_SECRET);
  const model = { admin: Admin, driver: Driver, user: User }[decoded.role];
  if (!['admin', 'driver', 'user'].includes(decoded.role) || !model || typeof decoded.id !== 'string') {
    throw new Error('Invalid session');
  }
  const account = await model.findById(decoded.id).select('-password');
  if (!account || account.role !== decoded.role || (decoded.role === 'admin' && !account.active)) {
    throw new Error('Invalid session');
  }
  return account;
}

module.exports = { authenticateToken };
