const PricingPolicy = require('../models/PricingPolicy');
const { AMBULANCE_CATEGORIES, PROVIDER_TYPES } = require('../constants/serviceCatalog');

exports.getActivePolicy = async (req, res) => {
  try {
    const { region = 'Jalandhar', state = 'Punjab', ambulanceCategory, providerType } = req.query;
    if (!AMBULANCE_CATEGORIES.includes(ambulanceCategory) || !PROVIDER_TYPES.includes(providerType)) {
      return res.status(400).json({ message: 'Valid ambulanceCategory and providerType query parameters are required' });
    }
    const policy = await PricingPolicy.findOne({
      region: new RegExp(`^${escapeRegExp(region)}$`, 'i'),
      state: new RegExp(`^${escapeRegExp(state)}$`, 'i'),
      ambulanceCategory,
      providerTypes: providerType,
      active: true,
      activeFrom: { $lte: new Date() }
    }).sort({ policyVersion: -1 });
    if (!policy) return res.status(404).json({ message: 'No active pricing policy found' });
    res.json(policy);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

function escapeRegExp(value) {
  return String(value || '').replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}
