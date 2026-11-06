const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');
const Admin = require('../models/Admin');
const Driver = require('../models/Driver');
const User = require('../models/User');
const { createAdmin, emailFilter, validateAdminInput } = require('../services/accountService');
const { authenticateToken } = require('../services/sessionService');

const adminID = '507f1f77bcf86cd799439011';
const details = { fullName: ' Operations Owner ', email: ' OWNER@Example.com ', password: 'test-only-long-password' };
const admin = { _id: adminID, id: adminID, fullName: 'Operations Owner', email: 'owner@example.com', role: 'admin', active: true };
let server;
let baseURL;
const previousSecret = process.env.JWT_SECRET;

before(async () => {
  process.env.JWT_SECRET = 'test-only-secret-that-is-not-a-production-credential';
  const app = express();
  app.use(express.json());
  app.use('/api/auth', require('../routes/authRoutes'));
  app.use('/api/admin', require('../routes/adminRoutes'));
  server = await new Promise((resolve, reject) => {
    const listener = app.listen(0, '127.0.0.1', () => resolve(listener));
    listener.on('error', reject);
  });
  baseURL = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  if (server) await new Promise(resolve => server.close(resolve));
  if (previousSecret === undefined) delete process.env.JWT_SECRET;
  else process.env.JWT_SECRET = previousSecret;
});

function token(role = 'admin', id = adminID) {
  return jwt.sign({ id, role }, process.env.JWT_SECRET, { expiresIn: '1h' });
}

function mockAccount(t, model, account) {
  t.mock.method(model, 'findById', () => ({ select: async () => account }));
}

function allowNewEmail(t) {
  for (const model of [Admin, Driver, User]) t.mock.method(model, 'exists', async () => null);
}

async function post(path, body) {
  return fetch(baseURL + path, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body)
  });
}

test('private setup validates input and ignores client-supplied account privileges', () => {
  const value = validateAdminInput({ ...details, active: false, permissions: ['anything'] });
  assert.equal(value.email, 'owner@example.com');
  assert.equal(value.fullName, 'Operations Owner');
  assert.equal(value.active, undefined);
  assert.equal(value.permissions, undefined);
  assert.throws(() => validateAdminInput({ ...details, password: 'short' }));
  assert.throws(() => validateAdminInput({ ...details, password: '🚑'.repeat(19) }));
  assert.throws(() => validateAdminInput({ ...details, email: { $ne: null } }));
  assert.throws(() => validateAdminInput({ ...details, fullName: '   ' }));
});

test('email lookup treats regex metacharacters literally and supports legacy casing', () => {
  const { email } = emailFilter(' Owner+ops@Example.com ');
  assert.ok(email.test('OWNER+OPS@EXAMPLE.COM'));
  assert.equal(email.test('ownerops@example.com'), false);
  assert.equal(email.test('owner+ops@exampleXcom'), false);
});

test('private setup hashes the password and returns no credentials or token', async t => {
  allowNewEmail(t);
  t.mock.method(Admin.collection, 'insertOne', async document => {
    assert.notEqual(document.password, details.password);
    assert.ok(await bcrypt.compare(details.password, document.password));
    assert.equal(document.role, 'admin');
    assert.equal(document.active, true);
    return { acknowledged: true, insertedId: document._id };
  });
  const result = await createAdmin(details);
  assert.equal(result.email, 'owner@example.com');
  assert.equal(result.password, undefined);
  assert.equal(result.token, undefined);
});

for (const [name, model] of [['administrator', Admin], ['driver', Driver], ['patient', User]]) {
  test(`setup refuses an email belonging to an existing ${name} without changing it`, async t => {
    allowNewEmail(t);
    model.exists.mock.mockImplementation(async () => ({ _id: adminID }));
    const create = t.mock.method(Admin, 'create', async () => { throw new Error('Must not create'); });
    await assert.rejects(createAdmin(details), /already belongs/);
    assert.equal(create.mock.callCount(), 0);
  });
}

test('public admin registration stays closed even if a legacy registration secret is supplied', async () => {
  const response = await post('/api/auth/register/admin', { ...details, registrationSecret: 'old-secret', role: 'admin' });
  assert.equal(response.status, 404);
});

test('normal login issues an admin session for provisioned credentials', async t => {
  t.mock.method(Admin, 'findOne', filter => {
    assert.ok(filter.email.test(admin.email));
    return { select: async () => ({ ...admin, matchPassword: async password => password === details.password }) };
  });
  const response = await post('/api/auth/login', { email: details.email, password: details.password, role: 'user' });
  assert.equal(response.status, 200);
  const body = await response.json();
  assert.equal(body.role, 'admin');
  assert.equal(jwt.verify(body.token, process.env.JWT_SECRET).role, 'admin');
  assert.equal(body.password, undefined);
});

test('inactive administrators cannot sign in or fall through to a different account', async t => {
  t.mock.method(Admin, 'findOne', () => ({ select: async () => ({ ...admin, active: false }) }));
  const lookup = t.mock.method(Driver, 'findOne', () => { throw new Error('Must not fall through'); });
  const response = await post('/api/auth/login', { email: admin.email, password: details.password });
  assert.equal(response.status, 401);
  assert.equal(lookup.mock.callCount(), 0);
});

test('wrong passwords and non-string login input are rejected', async t => {
  t.mock.method(Admin, 'findOne', () => ({ select: async () => ({ ...admin, matchPassword: async () => false }) }));
  assert.equal((await post('/api/auth/login', { email: admin.email, password: 'wrong' })).status, 401);
  assert.equal((await post('/api/auth/login', { email: { $ne: null }, password: 'wrong' })).status, 400);
});

for (const [role, model] of [['driver', Driver], ['user', User]]) {
  test(`${role} login ignores a requested admin role and cannot access admin controls`, async t => {
    t.mock.method(Admin, 'findOne', () => ({ select: async () => null }));
    if (role === 'user') t.mock.method(Driver, 'findOne', () => ({ select: async () => null }));
    const account = { ...admin, role, matchPassword: async () => true };
    t.mock.method(model, 'findOne', () => ({ select: async () => account }));
    mockAccount(t, model, account);
    const login = await post('/api/auth/login', { email: admin.email, password: details.password, role: 'admin' });
    const body = await login.json();
    assert.equal(body.role, role);
    const response = await fetch(baseURL + '/api/admin/me', { headers: { Authorization: `Bearer ${body.token}` } });
    assert.equal(response.status, 403);
  });
}

test('admin session endpoint requires authentication and returns only staff identity', async t => {
  assert.equal((await fetch(baseURL + '/api/admin/me')).status, 401);
  mockAccount(t, Admin, admin);
  const response = await fetch(baseURL + '/api/admin/me', { headers: { Authorization: `Bearer ${token()}` } });
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { _id: adminID, fullName: admin.fullName, email: admin.email, role: 'admin' });
});

test('disabled or deleted accounts invalidate existing HTTP and socket authentication', async t => {
  const lookup = t.mock.method(Admin, 'findById', () => ({ select: async () => ({ ...admin, active: false }) }));
  const existingToken = token();
  await assert.rejects(authenticateToken(existingToken));
  const response = await fetch(baseURL + '/api/admin/me', { headers: { Authorization: `Bearer ${existingToken}` } });
  assert.equal(response.status, 401);
  lookup.mock.mockImplementation(() => ({ select: async () => null }));
  await assert.rejects(authenticateToken(existingToken));
});

test('unsupported claims, mismatched database roles, and expired sessions are rejected', async t => {
  await assert.rejects(authenticateToken(token('owner')));
  mockAccount(t, Admin, { ...admin, role: 'user' });
  await assert.rejects(authenticateToken(token()));
  const expired = jwt.sign({ id: adminID, role: 'admin' }, process.env.JWT_SECRET, { expiresIn: -1 });
  await assert.rejects(authenticateToken(expired));
});
