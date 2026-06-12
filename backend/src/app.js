/**
 * Express application entry point.
 * Configures middleware, routes, and starts the server.
 */
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const rateLimit = require('express-rate-limit');

const config = require('./config');
const logger = require('./utils/logger');
const errorHandler = require('./middleware/errorHandler');

// Route imports
const authRoutes = require('./routes/auth.routes');
const enrollRoutes = require('./routes/enroll.routes');
const attendanceRoutes = require('./routes/attendance.routes');

const app = express();

// ── Security Middleware ──────────────────────────────────────
app.use(helmet());
app.use(cors({
  origin: '*', // Restrict in production
  methods: ['GET', 'POST'],
  allowedHeaders: ['Content-Type', 'Authorization'],
}));

// ── Rate Limiting ────────────────────────────────────────────
const limiter = rateLimit({
  windowMs: config.rateLimitWindowMs,
  max: config.rateLimitMax,
  message: {
    success: false,
    error: 'Too many requests. Please try again later.',
  },
  standardHeaders: true,
  legacyHeaders: false,
});
app.use(limiter);

// Stricter rate limit for enrollment
const enrollLimiter = rateLimit({
  windowMs: 60 * 60 * 1000, // 1 hour
  max: 3, // 3 enrollments per hour
  message: {
    success: false,
    error: 'Enrollment rate limit exceeded. Max 3 per hour.',
  },
});

// ── Body Parsing ─────────────────────────────────────────────
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: true, limit: '1mb' }));

// ── Request Logging ──────────────────────────────────────────
app.use(morgan('short', {
  stream: { write: (msg) => logger.info(msg.trim()) },
}));

// ── Trust proxy (for IP extraction behind reverse proxy) ────
app.set('trust proxy', 1);

// ── Routes ───────────────────────────────────────────────────
app.use('/api/auth', authRoutes);
app.use('/api/enroll', enrollLimiter, enrollRoutes);
app.use('/api/attendance', attendanceRoutes);

// ── Health Check ─────────────────────────────────────────────
app.get('/health', (req, res) => {
  res.json({
    status: 'healthy',
    service: 'absensi-backend',
    timestamp: new Date().toISOString(),
  });
});

// ── 404 Handler ──────────────────────────────────────────────
app.use((req, res) => {
  res.status(404).json({
    success: false,
    error: `Route not found: ${req.method} ${req.originalUrl}`,
  });
});

// ── Error Handler ────────────────────────────────────────────
app.use(errorHandler);

// ── Start Server ─────────────────────────────────────────────
app.listen(config.port, () => {
  logger.info(`Absensi backend started on port ${config.port}`);
  logger.info(`Environment: ${config.nodeEnv}`);
  logger.info(`ML service URL: ${config.mlServiceUrl}`);
});

module.exports = app;
