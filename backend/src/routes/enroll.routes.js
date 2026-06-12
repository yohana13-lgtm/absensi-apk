/**
 * Enrollment routes.
 */
const { Router } = require('express');
const authMiddleware = require('../middleware/auth.middleware');
const { uploadMultiple } = require('../middleware/upload.middleware');
const EnrollController = require('../controllers/enroll.controller');

const router = Router();

// POST /api/enroll — Upload 3-5 face images for enrollment
router.post('/', authMiddleware, uploadMultiple, EnrollController.enroll);

module.exports = router;
