require('dotenv').config();
const express = require('express');
const authRoutes = require('./routes/authRoutes');
const profileRoutes = require('./routes/profileRoutes');
const bookingRoutes = require('./routes/bookingRoutes');
const mongoose = require('mongoose');
const cors = require('cors');
const http = require('http');
const { Server } = require('socket.io');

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
app.use('/api/auth', authRoutes);
app.use('/api/user/profile', profileRoutes);
app.use('/api/bookings', bookingRoutes);

app.use((err, _req, res, _next) => {
  console.error(err);
  res.status(500).json({ message: 'Unexpected server error' });
});

// Socket.io for Real-time
io.on('connection', (socket) => {
  console.log(`🔌 New client connected: ${socket.id}`);
  
  socket.on('join', (role, userId) => {
    socket.join(`${role === 'driver' ? 'driver' : 'user'}:${userId}`);
    if (role === 'driver') {
      socket.join('drivers:available');
      console.log(`Driver ${userId} joined available-driver room`);
    }
  });

  socket.on('joinBooking', (bookingId) => {
    if (bookingId) socket.join(`booking:${bookingId}`);
  });

  socket.on('disconnect', () => {
    console.log(`❌ Client disconnected: ${socket.id}`);
  });
});

// Start Server
server.listen(PORT, () => {
  console.log(`🚀 Server running on port ${PORT}`);
});
