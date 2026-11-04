require('dotenv').config();
const mongoose = require('mongoose');
const PricingPolicy = require('../models/PricingPolicy');
const facilityCatalog = require('../constants/serviceCatalog').FACILITIES;
const policies = require('../seeds/jalandhar-pricing-policies.json');

const facilityMaximumPaise = {
  oxygen: 50000,
  trained_attendant: 70000,
  paramedic: 120000,
  ventilator: 180000,
  cardiac_monitor: 90000,
  wheelchair_support: 30000,
  other_approved_equipment: 100000
};

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('MONGODB_URI is required');
  await mongoose.connect(process.env.MONGODB_URI);
  for (const policy of policies) {
    const facilityMaximums = facilityCatalog.map(facility => ({
      facilityCode: facility.code,
      displayName: facility.label,
      maximumPaise: facilityMaximumPaise[facility.code],
      chargeWhen: ['ventilator', 'paramedic', 'trained_attendant'].includes(facility.code) ? 'reserved' : 'used',
      reservationChargePaise: ['ventilator', 'paramedic', 'trained_attendant'].includes(facility.code)
        ? Math.round(facilityMaximumPaise[facility.code] * 0.25)
        : 0
    }));
    await PricingPolicy.findOneAndUpdate(
      {
        region: policy.region,
        state: policy.state,
        ambulanceCategory: policy.ambulanceCategory,
        policyVersion: policy.policyVersion
      },
      { ...policy, facilityMaximums },
      { upsert: true, runValidators: true, new: true }
    );
  }
  console.log(`Seeded ${policies.length} configurable Jalandhar pricing policies`);
  await mongoose.disconnect();
}

run().catch(async error => {
  console.error(error.message);
  await mongoose.disconnect().catch(() => {});
  process.exitCode = 1;
});
