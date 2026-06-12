/**
 * Face embedding model — data access layer for the face_embeddings table.
 * Embeddings are stored as pgvector (512-dim).
 */
const db = require('../config/database');

const TABLE = 'face_embeddings';

const EmbeddingModel = {
  /**
   * Get all embeddings for a user.
   * Returns embedding as a parsed float array.
   */
  async findByUserId(userId) {
    const rows = await db(TABLE)
      .where({ user_id: userId })
      .orderBy('created_at', 'asc');

    return rows.map((row) => ({
      ...row,
      embedding: EmbeddingModel.parseEmbedding(row.embedding),
    }));
  },

  /**
   * Store a new embedding for a user.
   * @param {number} userId
   * @param {number[]} embedding - 512-dim float array
   * @param {number} quality - face quality score
   */
  async create(userId, embedding, quality) {
    // pgvector expects format: [0.1, 0.2, ...]
    const vectorStr = `[${embedding.join(',')}]`;

    const [row] = await db(TABLE)
      .insert({
        user_id: userId,
        embedding: db.raw(`?::vector`, [vectorStr]),
        quality,
        created_at: db.fn.now(),
      })
      .returning(['id', 'user_id', 'quality', 'created_at']);

    return row;
  },

  /**
   * Delete all embeddings for a user (re-enrollment).
   */
  async deleteByUserId(userId) {
    return db(TABLE).where({ user_id: userId }).del();
  },

  /**
   * Count embeddings for a user.
   */
  async countByUserId(userId) {
    const result = await db(TABLE)
      .where({ user_id: userId })
      .count('id as count')
      .first();
    return parseInt(result.count, 10);
  },

  /**
   * Parse pgvector string format to float array.
   * pgvector returns: "[0.1,0.2,0.3,...]"
   */
  parseEmbedding(vectorStr) {
    if (Array.isArray(vectorStr)) return vectorStr;
    if (typeof vectorStr === 'string') {
      const cleaned = vectorStr.replace(/[\[\]]/g, '');
      return cleaned.split(',').map(Number);
    }
    return [];
  },
};

module.exports = EmbeddingModel;
