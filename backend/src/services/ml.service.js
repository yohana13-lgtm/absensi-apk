/**
 * ML Service client — communicates with the Python FastAPI face recognition service.
 * Handles image forwarding, retries, and error mapping.
 */
const axios = require('axios');
const FormData = require('form-data');
const config = require('../config');
const logger = require('../utils/logger');

const ML_TIMEOUT = 30000; // 30s timeout for ML operations

const mlClient = axios.create({
  baseURL: config.mlServiceUrl,
  timeout: ML_TIMEOUT,
});

const MlService = {
  /**
   * Send an image to the ML service for face enrollment.
   * Returns embedding + quality metrics.
   *
   * @param {Buffer} imageBuffer - Image file buffer
   * @param {string} filename - Original filename
   * @returns {Object} { success, embedding, quality_score, face_count, bbox, error }
   */
  async enroll(imageBuffer, filename = 'image.jpg') {
    const form = new FormData();
    form.append('image', imageBuffer, {
      filename,
      contentType: 'image/jpeg',
    });

    try {
      const response = await mlClient.post('/enroll', form, {
        headers: form.getHeaders(),
        maxContentLength: 10 * 1024 * 1024,
      });
      return response.data;
    } catch (err) {
      return MlService._handleError(err, 'enroll');
    }
  },

  /**
   * Send an image + stored embeddings to the ML service for verification.
   * Returns match result with similarity scores.
   *
   * @param {Buffer} imageBuffer - Image file buffer
   * @param {number[][]} embeddings - Array of stored 512-dim embeddings
   * @param {string} filename - Original filename
   * @returns {Object} { success, matched, best_score, best_index, all_scores, error }
   */
  async verify(imageBuffer, embeddings, filename = 'image.jpg') {
    const form = new FormData();
    form.append('image', imageBuffer, {
      filename,
      contentType: 'image/jpeg',
    });
    form.append('embeddings', JSON.stringify(embeddings));

    try {
      const response = await mlClient.post('/verify', form, {
        headers: form.getHeaders(),
        maxContentLength: 10 * 1024 * 1024,
      });
      return response.data;
    } catch (err) {
      return MlService._handleError(err, 'verify');
    }
  },

  /**
   * Health check for ML service.
   */
  async healthCheck() {
    try {
      const response = await mlClient.get('/health', { timeout: 5000 });
      return response.data;
    } catch (err) {
      return { status: 'unhealthy', error: err.message };
    }
  },

  /**
   * Handle axios errors with consistent error mapping.
   */
  _handleError(err, operation) {
    if (err.response) {
      // ML service returned an error response
      const status = err.response.status;
      const detail = err.response.data?.detail || err.response.data?.error || 'Unknown ML error';

      logger.error(`ML ${operation} failed (HTTP ${status}): ${detail}`);

      return {
        success: false,
        error: detail,
        mlStatus: status,
      };
    }

    if (err.code === 'ECONNREFUSED') {
      logger.error(`ML service unreachable at ${config.mlServiceUrl}`);
      return {
        success: false,
        error: 'ml_service_unavailable',
        mlStatus: 503,
      };
    }

    if (err.code === 'ETIMEDOUT' || err.code === 'ECONNABORTED') {
      logger.error(`ML ${operation} timed out after ${ML_TIMEOUT}ms`);
      return {
        success: false,
        error: 'ml_service_timeout',
        mlStatus: 504,
      };
    }

    logger.error(`ML ${operation} unexpected error: ${err.message}`);
    return {
      success: false,
      error: `ml_error: ${err.message}`,
      mlStatus: 500,
    };
  },
};

module.exports = MlService;
