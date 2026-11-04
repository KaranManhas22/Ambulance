const express = require('express');
const router = express.Router();
const { registerPatient, registerDriver, registerAdmin, login } = require('../controllers/authController');

router.post('/register/patient', registerPatient);
router.post('/register/driver', registerDriver);
router.post('/register/admin', registerAdmin);
router.post('/login', login);

module.exports = router;
