const express = require('express');
const { createQuote } = require('../controllers/fareController');
const { protect, authorizeRoles } = require('../middlewares/authMiddleware');

const router = express.Router();
router.post('/quote', protect, authorizeRoles('user'), createQuote);

module.exports = router;
