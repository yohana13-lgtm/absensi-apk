/**
 * Multi-factor validation orchestrator.
 * Aggregates face match, liveness, GPS, and IP checks to determine attendance status.
 */
const config = require('../config');
const logger = require('../utils/logger');

const ValidationService = {
  /**
   * Run full multi-factor validation and determine attendance status.
   *
   * @param {Object} params
   * @param {Object} params.faceResult - ML service verify response
   * @param {Object} params.livenessData - Client liveness data { blink, smile, headTurn }
   * @param {Object} params.gpsResult - GPS validation result
   * @param {Object} params.ipResult - IP mismatch check result
   * @returns {Object} { status, rejectionReason, details, suspiciousReasons }
   */
  validate({ faceResult, livenessData, gpsResult, ipResult }) {
    const details = {};
    const suspiciousReasons = [];
    let status = 'valid';
    let rejectionReason = null;

    // ── 1. Face Recognition ──────────────────────────────────
    const facePass = faceResult.success &&
      faceResult.matched &&
      faceResult.best_score >= config.faceThreshold;

    details.face = {
      score: faceResult.best_score || 0,
      threshold: config.faceThreshold,
      passed: facePass,
      quality: faceResult.quality_score || 0,
    };

    if (!facePass) {
      status = 'rejected';
      if (!faceResult.success) {
        rejectionReason = `face_error: ${faceResult.error || 'unknown'}`;
      } else {
        rejectionReason = `face_score_below_threshold: ${faceResult.best_score?.toFixed(4)} < ${config.faceThreshold}`;
      }
    }

    // ── 2. Liveness Detection ────────────────────────────────
    const livenessPass = ValidationService._validateLiveness(livenessData);

    details.liveness = {
      passed: livenessPass,
      data: livenessData,
    };

    if (!livenessPass && status !== 'rejected') {
      status = 'rejected';
      rejectionReason = 'liveness_check_failed';
    }

    // ── 3. GPS Validation ────────────────────────────────────
    const gpsPass = gpsResult.valid === true;

    details.gps = {
      distance: gpsResult.distance,
      maxRadius: gpsResult.maxRadius,
      passed: gpsPass,
    };

    if (!gpsPass && status !== 'rejected') {
      status = 'rejected';
      rejectionReason = `gps_out_of_range: ${gpsResult.distance}m > ${gpsResult.maxRadius}m`;
    }

    // ── 4. IP Validation (sanity check — doesn't reject, flags suspicious) ──
    details.ip = {
      mismatch: ipResult.mismatch || false,
      distanceKm: ipResult.distanceKm,
    };

    if (ipResult.mismatch) {
      suspiciousReasons.push(
        `GPS-IP mismatch: ${ipResult.distanceKm}km apart`
      );
      // Downgrade to suspicious if currently valid
      if (status === 'valid') {
        status = 'suspicious';
      }
    }

    // ── 5. Additional heuristic checks ───────────────────────
    // Low face quality is suspicious but not rejectable
    if (faceResult.quality_score && faceResult.quality_score < 0.5 && status === 'valid') {
      suspiciousReasons.push(
        `Low face quality: ${faceResult.quality_score.toFixed(3)}`
      );
    }

    // Face score just barely above threshold is suspicious
    if (facePass && faceResult.best_score < config.faceThreshold + 0.05) {
      suspiciousReasons.push(
        `Borderline face match: ${faceResult.best_score.toFixed(4)}`
      );
    }

    logger.info(
      `Validation result: status=${status}, ` +
        `face=${facePass}, liveness=${livenessPass}, ` +
        `gps=${gpsPass}, ip_mismatch=${ipResult.mismatch}`
    );

    return {
      status,
      rejectionReason,
      details,
      suspiciousReasons,
    };
  },

  /**
   * Validate liveness data from the client.
   * Requires at least blink + one other challenge to pass.
   *
   * @param {Object} data - { blink, smile, headTurn }
   * @returns {boolean}
   */
  _validateLiveness(data) {
    if (!data || typeof data !== 'object') {
      logger.warn('Liveness data is missing or invalid');
      return false;
    }

    const { blink, smile, headTurn } = data;

    // Blink is mandatory
    if (!blink) {
      logger.warn('Liveness failed: blink not detected');
      return false;
    }

    // At least one additional challenge must pass
    if (!smile && !headTurn) {
      logger.warn('Liveness failed: neither smile nor headTurn detected');
      return false;
    }

    return true;
  },
};

module.exports = ValidationService;
