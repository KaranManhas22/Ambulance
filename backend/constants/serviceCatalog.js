const AMBULANCE_CATEGORIES = ['BLS', 'ALS', 'ICU', 'Neonatal'];
const PROVIDER_TYPES = ['hospital', 'private_ambulance', 'medical_transport'];
const DRIVER_VERIFICATION_STATUSES = [
  'pending_verification', 'approved', 'rejected', 'suspended'
];

const FACILITIES = [
  { code: 'oxygen', label: 'Oxygen' },
  { code: 'trained_attendant', label: 'Trained attendant' },
  { code: 'paramedic', label: 'Paramedic' },
  { code: 'ventilator', label: 'Ventilator' },
  { code: 'cardiac_monitor', label: 'Cardiac monitor' },
  { code: 'wheelchair_support', label: 'Wheelchair support' },
  { code: 'other_approved_equipment', label: 'Other approved equipment' }
];

const FACILITY_CODES = FACILITIES.map(facility => facility.code);

module.exports = {
  AMBULANCE_CATEGORIES,
  PROVIDER_TYPES,
  DRIVER_VERIFICATION_STATUSES,
  FACILITIES,
  FACILITY_CODES
};
