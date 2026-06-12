/**
 * Attendance model — data access layer for the attendance table.
 */
const db = require('../config/database');

const TABLE = 'attendance';

const AttendanceModel = {
  /**
   * Create a new attendance record.
   */
  async create(data) {
    const [record] = await db(TABLE)
      .insert({
        user_id: data.userId,
        photo_url: data.photoUrl || null,
        similarity_score: data.similarityScore,
        matched_embedding_id: data.matchedEmbeddingId || null,
        liveness_passed: data.livenessPassed,
        liveness_details: JSON.stringify(data.livenessDetails || {}),
        latitude: data.latitude,
        longitude: data.longitude,
        gps_valid: data.gpsValid,
        distance_meters: data.distanceMeters,
        location_id: data.locationId || null,
        ip_address: data.ipAddress,
        ip_location: JSON.stringify(data.ipLocation || {}),
        ip_gps_mismatch: data.ipGpsMismatch || false,
        status: data.status,
        rejection_reason: data.rejectionReason || null,
        device_info: JSON.stringify(data.deviceInfo || {}),
        created_at: db.fn.now(),
      })
      .returning('*');

    return record;
  },

  /**
   * Find attendance record by ID.
   */
  async findById(id) {
    return db(TABLE).where({ id }).first();
  },

  /**
   * Get today's attendance for a user (prevent duplicate check-in).
   */
  async findTodayByUserId(userId) {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    return db(TABLE)
      .where({ user_id: userId })
      .where('created_at', '>=', today.toISOString())
      .where('status', 'valid')
      .first();
  },

  /**
   * Get attendance history for a user.
   */
  async findByUserId(userId, { limit = 30, offset = 0 } = {}) {
    return db(TABLE)
      .where({ user_id: userId })
      .orderBy('created_at', 'desc')
      .limit(limit)
      .offset(offset);
  },
};

module.exports = AttendanceModel;
