/**
 * Application configuration — loaded from environment variables.
 * All config values are centralized here for easy management.
 */
require('dotenv').config();

const config = {
  // Server
  port: parseInt(process.env.PORT, 10) || 3000,
  nodeEnv: process.env.NODE_ENV || 'development',

  // Database (PostgreSQL)
  db: {
    host: process.env.DB_HOST || 'localhost',
    port: parseInt(process.env.DB_PORT, 10) || 5432,
    name: process.env.DB_NAME || 'absensi_db',
    user: process.env.DB_USER || 'absensi_user',
    password: process.env.DB_PASSWORD || 'absensi_secret_2024',
  },

  // ML Service
  mlServiceUrl: process.env.ML_SERVICE_URL || 'http://localhost:8000',

  // JWT
  jwtSecret: process.env.JWT_SECRET || 'change_this_to_a_secure_random_string',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '24h',

  // Face Recognition
  faceThreshold: parseFloat(process.env.FACE_THRESHOLD) || 0.8,
  minEnrollImages: parseInt(process.env.MIN_ENROLL_IMAGES, 10) || 3,
  maxEnrollImages: parseInt(process.env.MAX_ENROLL_IMAGES, 10) || 5,
  minFaceQuality: parseFloat(process.env.MIN_FACE_QUALITY) || 0.5,

  // GPS
  gpsRadiusM: parseInt(process.env.GPS_RADIUS_M, 10) || 100,
  officeLat: parseFloat(process.env.OFFICE_LAT) || -6.200000,
  officeLng: parseFloat(process.env.OFFICE_LNG) || 106.816666,

  // IP Geolocation
  ipGeoUrl: process.env.IP_GEO_URL || 'http://ip-api.com/json',
  ipGpsMismatchKm: parseInt(process.env.IP_GPS_MISMATCH_KM, 10) || 200,

  // Rate Limiting
  rateLimitWindowMs: parseInt(process.env.RATE_LIMIT_WINDOW_MS, 10) || 15 * 60 * 1000,
  rateLimitMax: parseInt(process.env.RATE_LIMIT_MAX, 10) || 100,
};

module.exports = config;
