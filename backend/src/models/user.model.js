/**
 * User model — data access layer for the users table.
 */
const db = require('../config/database');

const TABLE = 'users';

const UserModel = {
  /**
   * Find user by ID.
   */
  async findById(id) {
    return db(TABLE).where({ id }).first();
  },

  /**
   * Find user by email.
   */
  async findByEmail(email) {
    return db(TABLE).where({ email }).first();
  },

  /**
   * Find user by employee_id.
   */
  async findByEmployeeId(employeeId) {
    return db(TABLE).where({ employee_id: employeeId }).first();
  },

  /**
   * Create a new user.
   */
  async create({ employeeId, name, email, password }) {
    const [user] = await db(TABLE)
      .insert({
        employee_id: employeeId,
        name,
        email,
        password,
        is_enrolled: false,
        created_at: db.fn.now(),
        updated_at: db.fn.now(),
      })
      .returning('*');
    return user;
  },

  /**
   * Mark user as enrolled.
   */
  async setEnrolled(userId, enrolled = true) {
    const [user] = await db(TABLE)
      .where({ id: userId })
      .update({
        is_enrolled: enrolled,
        updated_at: db.fn.now(),
      })
      .returning('*');
    return user;
  },
};

module.exports = UserModel;
