const { createInterface } = require('node:readline/promises');
const { Writable } = require('node:stream');
const path = require('node:path');
const mongoose = require('mongoose');
const Admin = require('../models/Admin');
const { createAdmin, validateAdminInput } = require('../services/accountService');

async function run() {
  if (process.argv.includes('--help')) {
    console.log('Usage: npm run admin:create\nCreates a separate administrator account using MONGODB_URI from backend/.env.\nPrompts privately for the password. Existing accounts are never changed.');
    return;
  }
  if (!process.stdin.isTTY || !process.stdout.isTTY) {
    throw new Error('Run npm run admin:create in an interactive terminal. Password arguments and piped input are not supported.');
  }
  require('dotenv').config({ path: path.join(__dirname, '..', '.env'), quiet: true });
  if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI in the backend environment before creating an administrator.');

  let hidden = false;
  const output = new Writable({
    write(chunk, encoding, callback) {
      if (!hidden) process.stdout.write(chunk, encoding);
      callback();
    }
  });
  const prompt = createInterface({ input: process.stdin, output, terminal: true });
  prompt.on('SIGINT', () => prompt.close());
  async function passwordQuestion(label) {
    process.stdout.write(label);
    hidden = true;
    try { return await prompt.question(''); }
    finally { hidden = false; process.stdout.write('\n'); }
  }

  try {
    console.log('Create a RESQ administrator in the database configured by MONGODB_URI.');
    const fullName = await prompt.question('Full name: ');
    const email = await prompt.question('Administrator email: ');
    const phoneNumber = await prompt.question('Phone number (optional): ');
    const password = await passwordQuestion('Password (12+ characters, hidden): ');
    const confirmation = await passwordQuestion('Confirm password (hidden): ');
    if (password !== confirmation) throw new Error('Passwords do not match. No account was created.');
    const input = validateAdminInput({ fullName, email, phoneNumber, password });
    const confirmed = await prompt.question(`Create administrator ${input.email}? Type yes: `);
    if (confirmed.trim().toLowerCase() !== 'yes') {
      console.log('Cancelled. No account was created.');
      return;
    }
    await mongoose.connect(process.env.MONGODB_URI, { serverSelectionTimeoutMS: 8000 });
    await Admin.init(); // Ensure the unique-email index exists before inserting.
    const admin = await createAdmin(input);
    console.log(`Administrator created: ${admin.email}\nSign in with these credentials on the normal RESQ login screen.`);
  } finally {
    prompt.close();
    await mongoose.disconnect();
  }
}

run().catch(error => {
  // Driver errors can contain connection strings; don't log credentials or raw database errors.
  const safeMessage = error.name === 'Error' ? error.message
    : error.code === 11000 ? 'This administrator email already exists. No account was changed.'
    : error.code === 'ERR_USE_AFTER_CLOSE' || error.code === 'ABORT_ERR' ? 'Cancelled. No account was created.'
    : 'Administrator setup failed. Check database connectivity and configuration.';
  console.error(safeMessage);
  process.exitCode = 1;
});
