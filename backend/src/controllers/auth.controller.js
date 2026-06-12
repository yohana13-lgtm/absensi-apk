/**
 * Auth controller — minimal JWT-based authentication.
 * Register + Login only.
 */
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');
const UserModel = require('../models/user.model');
const config = require('../config');
const logger = require('../utils/logger');

const SALT_ROUNDS = 12;

const AuthController = {
  /**
   * POST /api/auth/register
   */
  async register(req, res) {
    const { employeeId, name, email, password } = req.body;

    // Validate required fields
    if (!employeeId || !name || !email || !password) {
      return res.status(400).json({
        success: false,
        error: 'All fields required: employeeId, name, email, password',
      });
    }

    if (password.length < 6) {
      return res.status(400).json({
        success: false,
        error: 'Password must be at least 6 characters',
      });
    }

    // Check existing user
    const existingEmail = await UserModel.findByEmail(email);
    if (existingEmail) {
      return res.status(409).json({
        success: false,
        error: 'Email already registered',
      });
    }

    const existingEmpId = await UserModel.findByEmployeeId(employeeId);
    if (existingEmpId) {
      return res.status(409).json({
        success: false,
        error: 'Employee ID already registered',
      });
    }

    // Hash password and create user
    const hashedPassword = await bcrypt.hash(password, SALT_ROUNDS);
    const user = await UserModel.create({
      employeeId,
      name,
      email,
      password: hashedPassword,
    });

    // Generate token
    const token = jwt.sign(
      { userId: user.id, email: user.email },
      config.jwtSecret,
      { expiresIn: config.jwtExpiresIn }
    );

    logger.info(`User registered: ${email} (${employeeId})`);

    return res.status(201).json({
      success: true,
      message: 'Registration successful',
      token,
      user: {
        id: user.id,
        employeeId: user.employee_id,
        name: user.name,
        email: user.email,
        isEnrolled: user.is_enrolled,
      },
    });
  },

  /**
   * POST /api/auth/login
   */
  async login(req, res) {
    const { email, password } = req.body;

    if (!email || !password) {
      return res.status(400).json({
        success: false,
        error: 'Email and password are required',
      });
    }

    // Find user
    const user = await UserModel.findByEmail(email);
    if (!user) {
      return res.status(401).json({
        success: false,
        error: 'Invalid email or password',
      });
    }

    // Verify password
    const passwordValid = await bcrypt.compare(password, user.password);
    if (!passwordValid) {
      return res.status(401).json({
        success: false,
        error: 'Invalid email or password',
      });
    }

    // Generate token
    const token = jwt.sign(
      { userId: user.id, email: user.email },
      config.jwtSecret,
      { expiresIn: config.jwtExpiresIn }
    );

    logger.info(`User logged in: ${email}`);

    return res.status(200).json({
      success: true,
      token,
      user: {
        id: user.id,
        employeeId: user.employee_id,
        name: user.name,
        email: user.email,
        isEnrolled: user.is_enrolled,
      },
    });
  },

  /**
   * GET /api/auth/profile
   * Returns the authenticated user's profile including enrollment status.
   */
  async profile(req, res) {
    const user = await UserModel.findById(req.user.id);
    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }
    return res.status(200).json({
      success: true,
      user: {
        id: user.id,
        employeeId: user.employee_id,
        name: user.name,
        email: user.email,
        isEnrolled: user.is_enrolled,
      },
    });
  },
};

module.exports = AuthController;
