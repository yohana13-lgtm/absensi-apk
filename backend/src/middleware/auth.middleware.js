/**
 * JWT authentication middleware.
 * Validates Bearer token and attaches user info to req.user.
 */
const jwt = require('jsonwebtoken');
const config = require('../config');
const UserModel = require('../models/user.model');
const logger = require('../utils/logger');

const authMiddleware = async (req, res, next) => {
  try {
    // Extract token from Authorization header
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return res.status(401).json({
        success: false,
        error: 'Missing or invalid Authorization header. Use: Bearer <token>',
      });
    }

    const token = authHeader.split(' ')[1];
    if (!token) {
      return res.status(401).json({
        success: false,
        error: 'Token is empty',
      });
    }

    // Verify token
    let decoded;
    try {
      decoded = jwt.verify(token, config.jwtSecret);
    } catch (err) {
      if (err.name === 'TokenExpiredError') {
        return res.status(401).json({
          success: false,
          error: 'Token has expired',
        });
      }
      return res.status(401).json({
        success: false,
        error: 'Invalid token',
      });
    }

    // Fetch user from DB
    const user = await UserModel.findById(decoded.userId);
    if (!user) {
      return res.status(401).json({
        success: false,
        error: 'User not found',
      });
    }

    // Attach user to request
    req.user = {
      id: user.id,
      employeeId: user.employee_id,
      name: user.name,
      email: user.email,
      isEnrolled: user.is_enrolled,
    };

    next();
  } catch (err) {
    logger.error('Auth middleware error:', err);
    return res.status(500).json({
      success: false,
      error: 'Authentication failed',
    });
  }
};

module.exports = authMiddleware;
