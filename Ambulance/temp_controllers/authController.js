const jwt = require('jsonwebtoken');
const User = require('../models/User');
const Driver = require('../models/Driver');

const generateToken = (id, role) => {
  return jwt.sign({ id, role }, process.env.JWT_SECRET || 'supersecret123', {
    expiresIn: '30d',
  });
};

exports.registerPatient = async (req, res) => {
  try {
    const { fullName, email, phoneNumber, password, emergencyContact, bloodGroup, medicalNotes } = req.body;

    const userExists = await User.findOne({ email });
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
    const { fullName, email, phoneNumber, password, licenseNumber, experienceYears, vehicleRegistration, category, equipment } = req.body;

    const driverExists = await Driver.findOne({ email });
    if (driverExists) {
      return res.status(400).json({ message: 'Driver already exists' });
    }

    const driver = await Driver.create({
      fullName, email, phoneNumber, password, licenseNumber, experienceYears, vehicleRegistration, category, equipment
    });

    if (driver) {
      res.status(201).json({
        _id: driver.id,
        fullName: driver.fullName,
        email: driver.email,
        role: driver.role,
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
    const { email, password } = req.body;

    // Check Driver first
    let user = await Driver.findOne({ email });
    let role = 'driver';
    
    // If not driver, check User
    if (!user) {
      user = await User.findOne({ email });
      role = 'user';
    }

    if (user && (await user.matchPassword(password))) {
      res.json({
        _id: user.id,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
        token: generateToken(user._id, user.role),
      });
    } else {
      res.status(401).json({ message: 'Invalid email or password' });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
