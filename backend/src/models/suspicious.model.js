/**
 * Suspicious activity log model.
 */
const db = require('../config/database');

const TABLE = 'suspicious_logs';

const SuspiciousLogModel = {
  /**
   * Log a suspicious activity.
   */
  async create({ userId, attendanceId, reason, severity = 'medium', metadata = {} }) {
    const [record] = await db(TABLE)
      .insert({
        user_id: userId,
        attendance_id: attendanceId,
        reason,
        severity,
        metadata: JSON.stringify(metadata),
        created_at: db.fn.now(),
      })
      .returning('*');

    return record;
  },

  /**
   * Get suspicious logs for a user.
   */
  async findByUserId(userId, { limit = 50 } = {}) {
    return db(TABLE)
      .where({ user_id: userId })
      .orderBy('created_at', 'desc')
      .limit(limit);
  },
};

module.exports = SuspiciousLogModel;
