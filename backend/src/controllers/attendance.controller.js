/**
 * Attendance controller — handles the full attendance submission pipeline.
 * Orchestrates face verification, liveness, GPS, IP checks, and stores result.
 */
const MlService = require('../services/ml.service');
const GpsService = require('../services/gps.service');
const IpService = require('../services/ip.service');
const ValidationService = require('../services/validation.service');
const EmbeddingModel = require('../models/embedding.model');
const AttendanceModel = require('../models/attendance.model');
const SuspiciousLogModel = require('../models/suspicious.model');
const logger = require('../utils/logger');

const AttendanceController = {
  /**
   * POST /api/attendance
   * Submit attendance with face image, liveness data, and GPS.
   */
  async submit(req, res) {
    const userId = req.user.id;
    const file = req.file;

    // ── Step 0: Pre-checks ───────────────────────────────────
    if (!req.user.isEnrolled) {
      return res.status(400).json({
        success: false,
        error: 'User is not enrolled. Please complete face enrollment first.',
      });
    }

    if (!file) {
      return res.status(400).json({
        success: false,
        error: 'Image file is required',
      });
    }

    // Check duplicate attendance today
    const existingToday = await AttendanceModel.findTodayByUserId(userId);
    if (existingToday) {
      return res.status(409).json({
        success: false,
        error: 'Already checked in today',
        attendance_id: existingToday.id,
      });
    }

    // Parse request body
    const latitude = parseFloat(req.body.latitude);
    const longitude = parseFloat(req.body.longitude);
    let livenessData;
    let deviceInfo;

    try {
      livenessData = typeof req.body.liveness === 'string'
        ? JSON.parse(req.body.liveness)
        : req.body.liveness;
    } catch {
      return res.status(400).json({
        success: false,
        error: 'Invalid liveness data format. Expected JSON: { blink, smile, headTurn }',
      });
    }

    try {
      deviceInfo = req.body.device_info
        ? (typeof req.body.device_info === 'string'
            ? JSON.parse(req.body.device_info)
            : req.body.device_info)
        : {};
    } catch {
      deviceInfo = {};
    }

    // Validate required fields
    if (isNaN(latitude) || isNaN(longitude)) {
      return res.status(400).json({
        success: false,
        error: 'Valid latitude and longitude are required',
      });
    }

    if (!livenessData) {
      return res.status(400).json({
        success: false,
        error: 'Liveness data is required',
      });
    }

    logger.info(`Attendance submission started for user ${userId}`);

    // ── Step 1: Fetch stored embeddings ──────────────────────
    const storedEmbeddings = await EmbeddingModel.findByUserId(userId);
    if (!storedEmbeddings || storedEmbeddings.length === 0) {
      return res.status(400).json({
        success: false,
        error: 'No face embeddings found. Please re-enroll.',
      });
    }

    const embeddingArrays = storedEmbeddings.map((e) => e.embedding);

    // ── Step 2: Face verification via ML service ─────────────
    const faceResult = await MlService.verify(
      file.buffer,
      embeddingArrays,
      file.originalname
    );

    logger.info(
      `Face verification: success=${faceResult.success}, ` +
        `score=${faceResult.best_score}, matched=${faceResult.matched}`
    );

    // ── Step 3: GPS validation ───────────────────────────────
    const gpsResult = GpsService.validateLocation(latitude, longitude);

    // ── Step 4: IP validation ────────────────────────────────
    const clientIp = IpService.extractClientIp(req);
    const ipLocation = await IpService.geolocateIp(clientIp);
    const ipMismatchResult = IpService.checkGpsIpMismatch(
      latitude,
      longitude,
      ipLocation
    );

    // ── Step 5: Multi-factor validation ──────────────────────
    const validationResult = ValidationService.validate({
      faceResult,
      livenessData,
      gpsResult,
      ipResult: ipMismatchResult,
    });

    // ── Step 6: Store attendance record ──────────────────────
    const matchedEmbedding = faceResult.best_index >= 0
      ? storedEmbeddings[faceResult.best_index]
      : null;

    const attendance = await AttendanceModel.create({
      userId,
      photoUrl: null, // Could store to object storage if needed
      similarityScore: faceResult.best_score || 0,
      matchedEmbeddingId: matchedEmbedding?.id || null,
      livenessPassed: validationResult.details.liveness.passed,
      livenessDetails: livenessData,
      latitude,
      longitude,
      gpsValid: gpsResult.valid,
      distanceMeters: gpsResult.distance,
      locationId: null, // Single office for now
      ipAddress: clientIp,
      ipLocation: ipLocation || {},
      ipGpsMismatch: ipMismatchResult.mismatch || false,
      status: validationResult.status,
      rejectionReason: validationResult.rejectionReason,
      deviceInfo,
    });

    // ── Step 7: Log suspicious activity ──────────────────────
    if (validationResult.suspiciousReasons.length > 0) {
      for (const reason of validationResult.suspiciousReasons) {
        await SuspiciousLogModel.create({
          userId,
          attendanceId: attendance.id,
          reason,
          severity: ipMismatchResult.mismatch ? 'high' : 'medium',
          metadata: {
            faceScore: faceResult.best_score,
            distance: gpsResult.distance,
            ipDistanceKm: ipMismatchResult.distanceKm,
          },
        });
      }
      logger.warn(
        `Suspicious activity logged for user ${userId}: ` +
          validationResult.suspiciousReasons.join('; ')
      );
    }

    logger.info(
      `Attendance recorded for user ${userId}: ` +
        `status=${validationResult.status}, id=${attendance.id}`
    );

    // ── Step 8: Return response ──────────────────────────────
    return res.status(validationResult.status === 'rejected' ? 400 : 200).json({
      success: validationResult.status !== 'rejected',
      status: validationResult.status,
      attendance_id: attendance.id,
      details: validationResult.details,
      rejection_reason: validationResult.rejectionReason,
    });
  },

  /**
   * GET /api/attendance/history
   * Get attendance history for the authenticated user.
   */
  async history(req, res) {
    const userId = req.user.id;
    const limit = Math.min(parseInt(req.query.limit, 10) || 30, 100);
    const offset = parseInt(req.query.offset, 10) || 0;

    const records = await AttendanceModel.findByUserId(userId, { limit, offset });

    return res.status(200).json({
      success: true,
      data: records,
      pagination: { limit, offset },
    });
  },
};

module.exports = AttendanceController;
