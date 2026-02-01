const express = require('express');
const cors = require('cors');
const http = require('http');
const socketIo = require('socket.io');
require('dotenv').config();

const db = require('./config/db');

const app = express();
const server = http.createServer(app);
const io = socketIo(server, {
  cors: {
    origin: '*',
    methods: ['GET', 'POST']
  }
});

// Middleware
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Test database connection
db.query('SELECT NOW()', (err, res) => {
  if (err) {
    console.error('❌ Database connection failed:', err.message);
  } else {
    console.log('✅ Database connected at:', res.rows[0].now);
  }
});


//admin logins
const bcrypt = require('bcrypt');
async function ensureStaticAdmin() {
  const email = 'alvinondieki5@gmail.com';
  const password = 'Alvin39042386@#&';

  const check = await db.query('SELECT id FROM users WHERE email = $1', [email]);
  if (check.rows.length === 0) {
    const hashed = await bcrypt.hash(password, 10);
    await db.query(`
      INSERT INTO users (full_name, email, phone, password_hash, user_type)
      VALUES ($1, $2, $3, $4, $5)
    `, ['Alvin Ondieki', email, '0700921906', hashed, 'admin']);
    console.log('✅ Static admin created');
  } else {
    console.log('✅ Static admin already exists');
  }
}


// Test route
app.get('/', (req, res) => {
  res.json({
    success: true,
    message: '🚗 AutoAssist API is running!',
    version: '1.0.0',
    timestamp: new Date().toISOString()
  });
});





// Import routes
const authRoutes = require('./routes/authRoutes');
const requestRoutes = require('./routes/requestRoutes');
const providerRoutes = require('./routes/providerRoutes');
const profileRoutes = require('./routes/profileRoutes');
const adminRoutes = require('./routes/adminRoutes');
const driverRoutes = require('./routes/driverRoutes');
const reviewRoutes = require('./routes/reviewRoutes');
const sosRoutes = require('./routes/sosRoutes');
const geocodeRoutes = require('./routes/geocodeRoutes');
const biddingRoutes = require('./routes/biddingRoutes');



// Use routes
app.use('/api/auth', authRoutes);
app.use('/api/requests', requestRoutes);
app.use('/api/provider', providerRoutes);
app.use('/api/profile', profileRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/driver', driverRoutes);
app.use('/api/reviews', reviewRoutes);
app.use('/api/sos', sosRoutes);
app.use('/api/geocode', geocodeRoutes);
app.use('/api/bidding', biddingRoutes);




// Health check route
app.get('/health', (req, res) => {
  res.json({
    status: 'OK',
    database: 'Connected',
    uptime: process.uptime()
  });
});

// Socket.io for real-time updates
io.on('connection', (socket) => {
  console.log('✅ Client connected:', socket.id);
  
  socket.on('disconnect', () => {
    console.log('❌ Client disconnected:', socket.id);
  });
});

// Make io accessible to routes
app.set('io', io);

ensureStaticAdmin();

// Start server
const PORT = process.env.PORT || 5000;
server.listen(PORT, () => {
  console.log(`🚀 AutoAssist Server running on port ${PORT}`);
  console.log(`📡 Environment: ${process.env.NODE_ENV}`);
  console.log(`🌐 API URL: http://localhost:${PORT}`);
});