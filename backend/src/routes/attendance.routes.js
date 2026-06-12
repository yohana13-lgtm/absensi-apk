/**
 * Attendance routes.
 */
const { Router } = require('express');
const authMiddleware = require('../middleware/auth.middleware');
const { uploadSingle } = require('../middleware/upload.middleware');
const AttendanceController = require('../controllers/attendance.controller');

const router = Router();

// POST /api/attendance — Submit attendance
router.post('/', authMiddleware, uploadSingle, AttendanceController.submit);

// GET /api/attendance/history — Get attendance history
router.get('/history', authMiddleware, AttendanceController.history);

module.exports = router;
