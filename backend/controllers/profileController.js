const User = require('../models/User');
const Driver = require('../models/Driver');

exports.getProfile = async (req, res) => {
  const user = req.user;
  if (user) {
    res.json(user);
  } else {
    res.status(404).json({ message: 'User not found' });
  }
};

exports.updateProfile = async (req, res) => {
  try {
    const user = req.user;

    if (user) {
      const patientFields = ['fullName', 'phoneNumber', 'emergencyContact', 'bloodGroup', 'medicalNotes'];
      const driverFields = [
        'fullName', 'phoneNumber', 'operatorName', 'vehicleRegistrationDocumentUrls',
        'insurance', 'equipmentPhotographUrls', 'medicalStaffDetails', 'maximumServiceRadiusKm'
      ];
      const allowedFields = user.role === 'driver' ? driverFields : patientFields;
      allowedFields.forEach(key => {
        if (Object.prototype.hasOwnProperty.call(req.body, key)) user[key] = req.body[key];
      });

      if (req.body.password) {
        user.password = req.body.password;
      }

      const updatedUser = await user.save();
      const safeUser = updatedUser.toObject();
      delete safeUser.password;
      res.json(safeUser);
    } else {
      res.status(404).json({ message: 'User not found' });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
