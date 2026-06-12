/**
 * IP validation service.
 * Extracts client IP, geolocates it, and checks for GPS-IP mismatch.
 */
const axios = require('axios');
const config = require('../config');
const GpsService = require('./gps.service');
const logger = require('../utils/logger');

const IpService = {
  /**
   * Extract the real client IP address from the request.
   * Handles reverse proxies (x-forwarded-for, cf-connecting-ip).
   *
   * @param {Object} req - Express request object
   * @returns {string} Client IP address
   */
  extractClientIp(req) {
    const forwarded = req.headers['x-forwarded-for'];
    const cfIp = req.headers['cf-connecting-ip'];
    const realIp = req.headers['x-real-ip'];

    let ip = cfIp || realIp || (forwarded ? forwarded.split(',')[0].trim() : null) || req.ip;

    // Strip IPv6 prefix if present
    if (ip && ip.startsWith('::ffff:')) {
      ip = ip.substring(7);
    }

    return ip || '0.0.0.0';
  },

  /**
   * Get geolocation data for an IP address.
   * Uses free ip-api.com service (45 requests/minute).
   *
   * @param {string} ipAddress
   * @returns {Object|null} { city, region, country, lat, lon, isp, query }
   */
  async geolocateIp(ipAddress) {
    // Skip for loopback/private IPs
    if (IpService._isPrivateIp(ipAddress)) {
      logger.info(`Skipping IP geolocation for private IP: ${ipAddress}`);
      return {
        city: 'Local',
        region: 'Local',
        country: 'Local',
        lat: 0,
        lon: 0,
        isp: 'Local Network',
        query: ipAddress,
        isPrivate: true,
      };
    }

    try {
      const response = await axios.get(
        `${config.ipGeoUrl}/${ipAddress}?fields=status,message,city,regionName,country,lat,lon,isp,query`,
        { timeout: 5000 }
      );

      if (response.data.status === 'fail') {
        logger.warn(`IP geolocation failed for ${ipAddress}: ${response.data.message}`);
        return null;
      }

      return {
        city: response.data.city,
        region: response.data.regionName,
        country: response.data.country,
        lat: response.data.lat,
        lon: response.data.lon,
        isp: response.data.isp,
        query: response.data.query,
        isPrivate: false,
      };
    } catch (err) {
      logger.error(`IP geolocation API error: ${err.message}`);
      return null;
    }
  },

  /**
   * Check if GPS and IP locations are significantly mismatched.
   * Returns true if the distance between GPS and IP geolocation exceeds threshold.
   *
   * @param {number} gpsLat - GPS latitude
   * @param {number} gpsLng - GPS longitude
   * @param {Object} ipLocation - IP geolocation result
   * @returns {Object} { mismatch, distanceKm, reason }
   */
  checkGpsIpMismatch(gpsLat, gpsLng, ipLocation) {
    if (!ipLocation || ipLocation.isPrivate) {
      return {
        mismatch: false,
        distanceKm: null,
        reason: 'ip_geolocation_unavailable',
      };
    }

    if (!ipLocation.lat || !ipLocation.lon) {
      return {
        mismatch: false,
        distanceKm: null,
        reason: 'ip_coordinates_missing',
      };
    }

    const distanceM = GpsService.calculateDistance(
      gpsLat,
      gpsLng,
      ipLocation.lat,
      ipLocation.lon
    );
    const distanceKm = Math.round(distanceM / 1000);
    const mismatch = distanceKm > config.ipGpsMismatchKm;

    if (mismatch) {
      logger.warn(
        `GPS-IP mismatch detected: ${distanceKm}km apart ` +
          `(threshold: ${config.ipGpsMismatchKm}km). ` +
          `GPS: (${gpsLat}, ${gpsLng}), IP: (${ipLocation.lat}, ${ipLocation.lon})`
      );
    }

    return { mismatch, distanceKm, reason: mismatch ? 'gps_ip_distance_exceeded' : null };
  },

  /**
   * Check if an IP address is private/loopback.
   */
  _isPrivateIp(ip) {
    if (!ip) return true;
    return (
      ip === '127.0.0.1' ||
      ip === '0.0.0.0' ||
      ip === '::1' ||
      ip.startsWith('10.') ||
      ip.startsWith('172.16.') ||
      ip.startsWith('172.17.') ||
      ip.startsWith('172.18.') ||
      ip.startsWith('172.19.') ||
      ip.startsWith('172.2') ||
      ip.startsWith('172.3') ||
      ip.startsWith('192.168.') ||
      ip.startsWith('169.254.')
    );
  },
};

module.exports = IpService;
