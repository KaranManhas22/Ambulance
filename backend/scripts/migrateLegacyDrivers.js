require('dotenv').config();
const mongoose = require('mongoose');
const Driver = require('../models/Driver');
const { FACILITIES } = require('../constants/serviceCatalog');

const shouldApply = process.argv.includes('--apply');
const facilityByLabel = new Map(FACILITIES.flatMap(item => [
  [item.code.toLowerCase(), item.code],
  [item.label.toLowerCase(), item.code]
]));

function normalizeFacilities(equipment = []) {
  const codes = new Set();
  for (const value of equipment) {
    const normalized = String(value || '').trim().toLowerCase().replaceAll('-', '_');
    const code = facilityByLabel.get(normalized) || facilityByLabel.get(normalized.replaceAll('_', ' '));
    if (code) codes.add(code);
  }
  return [...codes].map(facilityCode => ({
    facilityCode,
    available: true,
    verified: false,
    evidenceUrls: []
  }));
}

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('MONGODB_URI is required');
  await mongoose.connect(process.env.MONGODB_URI);
  const legacyDrivers = await Driver.find({
    $or: [
      { providerType: { $exists: false } },
      { operatorName: { $exists: false } },
      { serviceRegion: { $exists: false } },
      { maximumServiceRadiusKm: { $exists: false } }
    ]
  }).select('_id fullName category equipment providerType operatorName serviceRegion vehicleCategory availableFacilities maximumServiceRadiusKm');

  console.log(`${shouldApply ? 'Applying' : 'Dry run:'} ${legacyDrivers.length} legacy driver migration(s)`);
  if (!shouldApply) {
    console.log('No database records changed. Run npm run migrate:drivers:apply to apply.');
    return;
  }

  const operations = legacyDrivers.map(driver => {
    const set = {
      verificationStatus: 'pending_verification',
      isOnline: false
    };
    if (!driver.providerType) set.providerType = 'private_ambulance';
    if (!driver.operatorName) set.operatorName = driver.fullName;
    if (!driver.serviceRegion?.region || !driver.serviceRegion?.state) {
      set.serviceRegion = { region: 'Jalandhar', state: 'Punjab' };
    }
    if (!driver.vehicleCategory) set.vehicleCategory = driver.category;
    if (!driver.maximumServiceRadiusKm) set.maximumServiceRadiusKm = 50;
    if (!driver.availableFacilities?.length) set.availableFacilities = normalizeFacilities(driver.equipment);
    return { updateOne: { filter: { _id: driver._id }, update: { $set: set, $unset: { approvedRateCard: 1 } } } };
  });
  if (operations.length) await Driver.bulkWrite(operations);
  console.log(`Migrated ${operations.length} driver(s); every migrated account requires fresh admin verification.`);
}

run()
  .catch(error => {
    console.error(error.message);
    process.exitCode = 1;
  })
  .finally(() => mongoose.disconnect().catch(() => {}));
