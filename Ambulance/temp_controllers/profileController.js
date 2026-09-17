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
      // Update fields dynamically
      Object.keys(req.body).forEach(key => {
        if (key !== 'password') {
          user[key] = req.body[key];
        }
      });

      if (req.body.password) {
        user.password = req.body.password;
      }

      const updatedUser = await user.save();
      res.json(updatedUser);
    } else {
      res.status(404).json({ message: 'User not found' });
    }
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};
