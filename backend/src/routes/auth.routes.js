/**
 * Auth routes — register, login, and profile.
 */
const { Router } = require('express');
const AuthController = require('../controllers/auth.controller');
const authenticate = require('../middleware/auth.middleware');

const router = Router();

// POST /api/auth/register
router.post('/register', AuthController.register);

// POST /api/auth/login
router.post('/login', AuthController.login);

// GET /api/auth/profile (requires JWT)
router.get('/profile', authenticate, AuthController.profile);

module.exports = router;
