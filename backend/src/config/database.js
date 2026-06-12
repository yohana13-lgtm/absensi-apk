/**
 * Database connection singleton using Knex.
 */
const knex = require('knex');
const knexConfig = require('./knexfile');
const logger = require('../utils/logger');

const db = knex(knexConfig);

// Test connection on import
db.raw('SELECT 1')
  .then(() => logger.info('Database connected successfully'))
  .catch((err) => {
    logger.error('Database connection failed:', err.message);
    process.exit(1);
  });

module.exports = db;
