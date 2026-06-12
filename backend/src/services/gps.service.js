/**
 * GPS validation service.
 * Implements Haversine distance calculation and radius validation.
 */
const config = require('../config');
const logger = require('../utils/logger');

const EARTH_RADIUS_M = 6371000; // Earth radius in meters

const GpsService = {
  /**
   * Calculate distance between two geographic points using the Haversine formula.
   *
   * @param {number} lat1 - Latitude of point 1 (degrees)
   * @param {number} lon1 - Longitude of point 1 (degrees)
   * @param {number} lat2 - Latitude of point 2 (degrees)
   * @param {number} lon2 - Longitude of point 2 (degrees)
   * @returns {number} Distance in meters
   */
  calculateDistance(lat1, lon1, lat2, lon2) {
    const dLat = GpsService._toRadians(lat2 - lat1);
    const dLon = GpsService._toRadians(lon2 - lon1);

    const a =
      Math.sin(dLat / 2) * Math.sin(dLat / 2) +
      Math.cos(GpsService._toRadians(lat1)) *
        Math.cos(GpsService._toRadians(lat2)) *
        Math.sin(dLon / 2) *
        Math.sin(dLon / 2);

    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return EARTH_RADIUS_M * c;
  },

  /**
   * Validate that GPS coordinates are within the allowed radius of the office.
   *
   * @param {number} latitude - User's latitude
   * @param {number} longitude - User's longitude
   * @returns {Object} { valid, distance, maxRadius, officeLat, officeLng }
   */
  validateLocation(latitude, longitude) {
    // Input validation
    if (!GpsService._isValidCoordinate(latitude, longitude)) {
      logger.warn(`Invalid GPS coordinates: lat=${latitude}, lng=${longitude}`);
      return {
        valid: false,
        distance: null,
        error: 'invalid_coordinates',
        maxRadius: config.gpsRadiusM,
      };
    }

    const distance = GpsService.calculateDistance(
      latitude,
      longitude,
      config.officeLat,
      config.officeLng
    );

    const roundedDistance = Math.round(distance * 100) / 100; // 2 decimal places
    const valid = roundedDistance <= config.gpsRadiusM;

    logger.info(
      `GPS validation: distance=${roundedDistance}m, ` +
        `radius=${config.gpsRadiusM}m, valid=${valid}`
    );

    return {
      valid,
      distance: roundedDistance,
      maxRadius: config.gpsRadiusM,
      officeLat: config.officeLat,
      officeLng: config.officeLng,
    };
  },

  /**
   * Validate coordinate values are within valid ranges.
   */
  _isValidCoordinate(lat, lng) {
    if (typeof lat !== 'number' || typeof lng !== 'number') return false;
    if (isNaN(lat) || isNaN(lng)) return false;
    if (lat < -90 || lat > 90) return false;
    if (lng < -180 || lng > 180) return false;
    // Reject null island (0,0) — almost certainly fake
    if (lat === 0 && lng === 0) return false;
    return true;
  },

  /**
   * Convert degrees to radians.
   */
  _toRadians(degrees) {
    return (degrees * Math.PI) / 180;
  },
};

module.exports = GpsService;
