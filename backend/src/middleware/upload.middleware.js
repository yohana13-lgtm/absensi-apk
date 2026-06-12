/**
 * File upload middleware using Multer.
 * Configures memory storage (no disk writes) with size and type limits.
 */
const multer = require('multer');
const logger = require('../utils/logger');

// Memory storage — files stored in req.file.buffer
const storage = multer.memoryStorage();

// File filter — images only
const imageFilter = (req, file, cb) => {
  const allowedMimes = ['image/jpeg', 'image/png', 'image/bmp', 'image/webp'];

  if (allowedMimes.includes(file.mimetype)) {
    cb(null, true);
  } else {
    logger.warn(`Rejected file upload: ${file.mimetype} (${file.originalname})`);
    cb(new Error(`Invalid file type: ${file.mimetype}. Allowed: JPEG, PNG, BMP, WEBP`), false);
  }
};

/**
 * Single image upload (for attendance verification).
 * Field name: 'image'
 */
const uploadSingle = multer({
  storage,
  fileFilter: imageFilter,
  limits: {
    fileSize: 10 * 1024 * 1024, // 10MB
    files: 1,
  },
}).single('image');

/**
 * Multiple image upload (for enrollment).
 * Field name: 'images'
 * Min: 3, Max: 5
 */
const uploadMultiple = multer({
  storage,
  fileFilter: imageFilter,
  limits: {
    fileSize: 10 * 1024 * 1024, // 10MB per file
    files: 5,
  },
}).array('images', 5);

/**
 * Wraps multer middleware to provide clean error handling.
 */
const handleUploadError = (uploadFn) => (req, res, next) => {
  uploadFn(req, res, (err) => {
    if (err instanceof multer.MulterError) {
      if (err.code === 'LIMIT_FILE_SIZE') {
        return res.status(400).json({
          success: false,
          error: 'File too large. Maximum size is 10MB.',
        });
      }
      if (err.code === 'LIMIT_FILE_COUNT') {
        return res.status(400).json({
          success: false,
          error: 'Too many files. Maximum is 5.',
        });
      }
      return res.status(400).json({
        success: false,
        error: `Upload error: ${err.message}`,
      });
    }

    if (err) {
      return res.status(400).json({
        success: false,
        error: err.message,
      });
    }

    next();
  });
};

module.exports = {
  uploadSingle: handleUploadError(uploadSingle),
  uploadMultiple: handleUploadError(uploadMultiple),
};
