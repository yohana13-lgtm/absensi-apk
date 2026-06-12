/**
 * Enrollment controller — handles face enrollment flow.
 * Receives 3-5 images, forwards each to ML service, stores resulting embeddings.
 */
const MlService = require('../services/ml.service');
const EmbeddingModel = require('../models/embedding.model');
const UserModel = require('../models/user.model');
const config = require('../config');
const logger = require('../utils/logger');

const EnrollController = {
  /**
   * POST /api/enroll
   * Enroll a user's face with 3-5 images.
   */
  async enroll(req, res) {
    const userId = req.user.id;
    const files = req.files;

    // ── Step 1: Validate image count ──
    if (!files || files.length < config.minEnrollImages) {
      return res.status(400).json({
        success: false,
        error: `Minimum ${config.minEnrollImages} images required. Received: ${files?.length || 0}`,
      });
    }

    if (files.length > config.maxEnrollImages) {
      return res.status(400).json({
        success: false,
        error: `Maximum ${config.maxEnrollImages} images allowed. Received: ${files.length}`,
      });
    }

    logger.info(`Enrollment started for user ${userId} with ${files.length} images`);

    // ── Step 2: Process each image through ML service ──
    const results = [];
    const errors = [];

    for (let i = 0; i < files.length; i++) {
      const file = files[i];
      logger.info(`Processing enrollment image ${i + 1}/${files.length} for user ${userId}`);

      const mlResult = await MlService.enroll(file.buffer, file.originalname);

      if (!mlResult.success) {
        errors.push({
          index: i,
          filename: file.originalname,
          error: mlResult.error,
        });
        logger.warn(`Enrollment image ${i + 1} failed: ${mlResult.error}`);
        continue;
      }

      // Check quality
      if (mlResult.quality_score < config.minFaceQuality) {
        errors.push({
          index: i,
          filename: file.originalname,
          error: `low_quality: ${mlResult.quality_score.toFixed(3)} < ${config.minFaceQuality}`,
        });
        logger.warn(
          `Enrollment image ${i + 1} quality too low: ${mlResult.quality_score}`
        );
        continue;
      }

      results.push({
        embedding: mlResult.embedding,
        quality: mlResult.quality_score,
        index: i,
      });
    }

    // ── Step 3: Validate minimum successful extractions ──
    if (results.length < config.minEnrollImages) {
      return res.status(400).json({
        success: false,
        error: `Need at least ${config.minEnrollImages} valid face images. ` +
          `Only ${results.length} passed validation.`,
        details: errors,
      });
    }

    // ── Step 4: Delete old embeddings (re-enrollment) ──
    const existingCount = await EmbeddingModel.countByUserId(userId);
    if (existingCount > 0) {
      logger.info(`Deleting ${existingCount} existing embeddings for user ${userId}`);
      await EmbeddingModel.deleteByUserId(userId);
    }

    // ── Step 5: Store new embeddings ──
    const storedEmbeddings = [];
    for (const result of results) {
      const stored = await EmbeddingModel.create(
        userId,
        result.embedding,
        result.quality
      );
      storedEmbeddings.push(stored);
    }

    // ── Step 6: Mark user as enrolled ──
    await UserModel.setEnrolled(userId, true);

    logger.info(
      `Enrollment complete for user ${userId}: ` +
        `${storedEmbeddings.length} embeddings stored`
    );

    return res.status(200).json({
      success: true,
      enrolled_count: storedEmbeddings.length,
      message: 'Face enrollment successful',
      warnings: errors.length > 0 ? errors : undefined,
    });
  },
};

module.exports = EnrollController;
