require('dotenv').config();
if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
  throw new Error('JWT_SECRET must be configured with at least 32 characters');
}
const express = require('express');
const authRoutes = require('./routes/authRoutes');
const profileRoutes = require('./routes/profileRoutes');
const bookingRoutes = require('./routes/bookingRoutes');
const pricingRoutes = require('./routes/pricingRoutes');
const fareRoutes = require('./routes/fareRoutes');
const driverRoutes = require('./routes/driverRoutes');
const adminRoutes = require('./routes/adminRoutes');
const mongoose = require('mongoose');
const cors = require('cors');
const http = require('http');
const { Server } = require('socket.io');
const jwt = require('jsonwebtoken');
const User = require('./models/User');
const Driver = require('./models/Driver');
const Admin = require('./models/Admin');
const Booking = require('./models/Booking');
const ProviderRateCard = require('./models/ProviderRateCard');
const { createRateLimit } = require('./middlewares/rateLimit');
const { canAccessBooking } = require('./services/bookingRules');

const app = express();
app.set('trust proxy', 1);

const allowedOrigins = process.env.CORS_ORIGINS
  ? process.env.CORS_ORIGINS.split(',').map(origin => origin.trim())
  : '*';
const server = http.createServer(app);
const io = new Server(server, {
  cors: {
    origin: allowedOrigins,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE']
  }
});

// Middleware
app.use(cors({ origin: allowedOrigins }));
app.use(express.json());
app.use(express.urlencoded({ extended: false }));

let databaseReady = false;

app.get('/health', (_req, res) => {
  res.status(databaseReady ? 200 : 503).json({
    status: databaseReady ? 'ok' : 'degraded',
    service: 'ambulance-api',
    database: databaseReady ? 'connected' : 'disconnected'
  });
});

// Make io accessible in routes
app.set('io', io);

// Database Connection
const PORT = process.env.PORT || 3000;
const MONGODB_URI = process.env.MONGODB_URI || 'mongodb://localhost:27017/ambulance-app';

mongoose.connection.on('connected', () => {
  databaseReady = true;
  console.log('✅ MongoDB Connected');
});
mongoose.connection.on('disconnected', () => {
  databaseReady = false;
  console.error('❌ MongoDB Disconnected');
});
mongoose.connection.on('error', (err) => {
  databaseReady = false;
  console.error('❌ MongoDB Connection Error:', err.message);
});

mongoose.connect(MONGODB_URI, {
  serverSelectionTimeoutMS: 8000,
  connectTimeoutMS: 8000
}).catch(err => console.error('❌ MongoDB Connection Error:', err.message));

// Basic Route
app.get('/', (req, res) => {
  res.send('Ambulance API is running...');
});

// API Routes
const apiLimit = createRateLimit({ windowMs: 60000, maximum: 300, message: 'Too many requests; please try again shortly' });
const authLimit = createRateLimit({ windowMs: 15 * 60000, maximum: 30, message: 'Too many authentication attempts; please wait and retry' });
const quoteLimit = createRateLimit({ windowMs: 60000, maximum: 20, message: 'Too many quote requests; please wait a moment' });
app.use('/api', apiLimit);
app.use('/api/auth', authLimit, authRoutes);
app.use('/api/user/profile', profileRoutes);
app.use('/api/bookings', bookingRoutes);
app.use('/api/pricing', pricingRoutes);
app.use('/api/fares', quoteLimit, fareRoutes);
app.use('/api/driver', driverRoutes);
app.use('/api/admin', adminRoutes);

app.use((err, _req, res, _next) => {
  console.error(err);
  res.status(500).json({ message: 'Unexpected server error' });
});

// Socket.io for Real-time
io.use(async (socket, next) => {
  try {
    const token = socket.handshake.auth?.token;
    if (!token) return next(new Error('Authentication required'));
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    let account;
    if (decoded.role === 'driver') account = await Driver.findById(decoded.id).select('-password');
    else if (decoded.role === 'admin') account = await Admin.findById(decoded.id);
    else account = await User.findById(decoded.id).select('-password');
    if (!account) return next(new Error('Account not found'));
    socket.user = account;
    socket.userRole = decoded.role;
    return next();
  } catch (_error) {
    return next(new Error('Invalid socket session'));
  }
});

io.on('connection', (socket) => {
  console.log(`🔌 New client connected: ${socket.id}`);
  
  socket.on('join', async () => {
    const userId = socket.user._id.toString();
    socket.join(`${socket.userRole === 'driver' ? 'driver' : socket.userRole}:${userId}`);
    if (socket.userRole === 'driver') {
      const driver = await Driver.findById(userId);
      const hasApprovedRateCard = await ProviderRateCard.exists({ driverId: userId, status: 'approved' });
      if (driver?.verificationStatus === 'approved' && driver.isOnline && hasApprovedRateCard) {
        console.log(`Approved driver ${userId} is ready for targeted dispatch`);
      }
    }
  });

  socket.on('joinBooking', async (bookingId) => {
    if (!bookingId) return;
    const booking = await Booking.findById(bookingId).select('patientId driverId');
    const userId = socket.user._id.toString();
    if (booking && canAccessBooking({ _id: userId, role: socket.userRole }, booking)) {
      socket.join(`booking:${bookingId}`);
    }
  });

  socket.on('disconnect', () => {
    console.log(`❌ Client disconnected: ${socket.id}`);
  });
});

// Start Server
server.listen(PORT, () => {
  console.log(`🚀 Server running on port ${PORT}`);
});
