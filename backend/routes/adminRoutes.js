const express = require('express');
const controller = require('../controllers/adminController');
const { protect, authorizeRoles } = require('../middlewares/authMiddleware');

const router = express.Router();
router.use(protect, authorizeRoles('admin'));

router.get('/me', (req, res) => {
  const { id, fullName, email } = req.user;
  res.json({ _id: id, fullName, email, role: 'admin' });
});

router.get('/pricing-policies', controller.listPricingPolicies);
router.post('/pricing-policies', controller.createPricingPolicy);
router.put('/pricing-policies/:id', controller.updatePricingPolicy);
router.get('/rate-cards/pending', controller.listPendingRateCards);
router.put('/rate-cards/:id/approve', controller.approveRateCard);
router.put('/rate-cards/:id/reject', controller.rejectRateCard);
router.get('/drivers', controller.listDrivers);
router.put('/drivers/:id/verification', controller.updateDriverVerification);
router.put('/drivers/:id/availability', controller.updateVehicleAvailability);
router.get('/fare-disputes', controller.listFareDisputes);
router.put('/fare-disputes/:id/resolve', controller.resolveFareDispute);
router.get('/analytics', controller.getAnalytics);

module.exports = router;
