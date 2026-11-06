const express = require('express');
const router = express.Router();
const { registerPatient, registerDriver, login } = require('../controllers/authController');

router.post('/register/patient', registerPatient);
router.post('/register/driver', registerDriver);
// Admin accounts are provisioned privately with npm run admin:create.
router.post('/login', login);

module.exports = router;
