const jwt = require('jsonwebtoken');
const User = require('../models/User');
const Driver = require('../models/Driver');
const Admin = require('../models/Admin');
const { normalizeEmail, emailFilter, emailIsRegistered } = require('../services/accountService');
const { PROVIDER_TYPES, AMBULANCE_CATEGORIES, FACILITY_CODES } = require('../constants/serviceCatalog');

const generateToken = (id, role) => {
  return jwt.sign({ id, role }, process.env.JWT_SECRET, {
    expiresIn: '30d',
  });
};

exports.registerPatient = async (req, res) => {
  try {
    const { fullName, phoneNumber, password, emergencyContact, bloodGroup, medicalNotes } = req.body;
    const email = normalizeEmail(req.body.email);

    const userExists = await emailIsRegistered(email);
    if (userExists) {
      return res.status(400).json({ message: 'User already exists' });
    }

    const user = await User.create({
      fullName, email, phoneNumber, password, emergencyContact, bloodGroup, medicalNotes
    });

    if (user) {
      res.status(201).json({
        _id: user.id,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
        token: generateToken(user._id, user.role),
      });
    } else {
      res.status(400).json({ message: 'Invalid user data' });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.registerDriver = async (req, res) => {
  try {
    const {
      fullName, phoneNumber, password, licenseNumber, experienceYears,
      vehicleRegistration, category, providerType, operatorName, serviceRegion,
      vehicleCategory, vehicleRegistrationDocumentUrls, insurance,
      equipmentPhotographUrls, medicalStaffDetails, availableFacilities,
      maximumServiceRadiusKm
    } = req.body;
    const email = normalizeEmail(req.body.email);

    if (!AMBULANCE_CATEGORIES.includes(category) || !PROVIDER_TYPES.includes(providerType)) {
      return res.status(400).json({ message: 'A valid ambulance category and provider type are required' });
    }
    if (!serviceRegion?.region || !serviceRegion?.state || !operatorName || !vehicleCategory) {
      return res.status(400).json({ message: 'Operator, service region, and vehicle category are required' });
    }
    const facilities = (availableFacilities || []).map(facility => ({
      facilityCode: facility.facilityCode,
      available: Boolean(facility.available),
      verified: false,
      evidenceUrls: Array.isArray(facility.evidenceUrls) ? facility.evidenceUrls : []
    }));
    if (facilities.some(facility => !FACILITY_CODES.includes(facility.facilityCode))) {
      return res.status(400).json({ message: 'One or more facilities are not supported' });
    }

    const driverExists = await emailIsRegistered(email);
    if (driverExists) {
      return res.status(400).json({ message: 'Driver already exists' });
    }

    const driver = await Driver.create({
      fullName, email, phoneNumber, password, licenseNumber, experienceYears,
      vehicleRegistration, category, providerType, operatorName, serviceRegion,
      vehicleCategory, vehicleRegistrationDocumentUrls, insurance,
      equipmentPhotographUrls, medicalStaffDetails, availableFacilities: facilities,
      maximumServiceRadiusKm
    });

    if (driver) {
      res.status(201).json({
        _id: driver.id,
        fullName: driver.fullName,
        email: driver.email,
        role: driver.role,
        verificationStatus: driver.verificationStatus,
        token: generateToken(driver._id, driver.role),
      });
    } else {
      res.status(400).json({ message: 'Invalid driver data' });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.login = async (req, res) => {
  try {
    const email = normalizeEmail(req.body.email);
    const { password } = req.body;
    if (!email || typeof password !== 'string' || !password) {
      return res.status(400).json({ message: 'Email and password are required' });
    }
    const filter = emailFilter(email);

    // Administrator credentials are stored separately and can be disabled centrally.
    let user = await Admin.findOne(filter).select('+password');
    let role = 'admin';
    if (user && !user.active) return res.status(401).json({ message: 'Invalid email or password' });

    if (!user) {
      user = await Driver.findOne(filter).select('+password');
      role = 'driver';
    }
    
    // If not driver, check User
    if (!user) {
      user = await User.findOne(filter).select('+password');
      role = 'user';
    }

    if (user && (await user.matchPassword(password))) {
      res.json({
        _id: user.id,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
        verificationStatus: role === 'driver' ? user.verificationStatus : undefined,
        token: generateToken(user._id, user.role),
      });
    } else {
      res.status(401).json({ message: 'Invalid email or password' });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
