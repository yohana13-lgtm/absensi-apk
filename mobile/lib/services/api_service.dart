import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/app_config.dart';
import '../models/attendance_result.dart';
import '../models/user.dart';

/// API service — handles all HTTP communication with the backend.
class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  late final Dio _dio;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  ApiService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 120), // Increased for large image uploads
    ));

    // Add JWT interceptor
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.read(key: 'jwt_token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) {
        if (error.response?.statusCode == 401) {
          // Token expired — could trigger re-login
          _storage.delete(key: 'jwt_token');
        }
        handler.next(error);
      },
    ));
  }

  // ── Auth ─────────────────────────────────────────────────

  /// Register a new user.
  Future<Map<String, dynamic>> register({
    required String employeeId,
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _dio.post('/auth/register', data: {
      'employeeId': employeeId,
      'name': name,
      'email': email,
      'password': password,
    });

    if (response.data['token'] != null) {
      await _storage.write(key: 'jwt_token', value: response.data['token']);
    }

    return response.data;
  }

  /// Login with email and password.
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post('/auth/login', data: {
      'email': email,
      'password': password,
    });

    if (response.data['token'] != null) {
      await _storage.write(key: 'jwt_token', value: response.data['token']);
    }

    return response.data;
  }

  /// Logout (clear token).
  Future<void> logout() async {
    await _storage.delete(key: 'jwt_token');
  }

  /// Check if user has a stored token.
  Future<bool> hasToken() async {
    final token = await _storage.read(key: 'jwt_token');
    return token != null && token.isNotEmpty;
  }

  /// Get current user profile including isEnrolled status.
  Future<Map<String, dynamic>> getProfile() async {
    final response = await _dio.get('/auth/profile');
    return response.data as Map<String, dynamic>;
  }

  // ── Enrollment ───────────────────────────────────────────

  /// Enroll user face with 3-5 images.
  Future<Map<String, dynamic>> enrollFaces(List<File> imageFiles) async {
    final formData = FormData();

    for (int i = 0; i < imageFiles.length; i++) {
      formData.files.add(MapEntry(
        'images',
        await MultipartFile.fromFile(
          imageFiles[i].path,
          filename: 'enroll_$i.jpg',
        ),
      ));
    }

    final response = await _dio.post('/enroll', data: formData);
    return response.data;
  }

  // ── Attendance ───────────────────────────────────────────

  /// Submit attendance with image, GPS, liveness data.
  Future<AttendanceResult> submitAttendance({
    required Uint8List imageBytes,
    required double latitude,
    required double longitude,
    required Map<String, bool> livenessData,
    Map<String, dynamic>? deviceInfo,
  }) async {
    final formData = FormData.fromMap({
      'image': MultipartFile.fromBytes(
        imageBytes,
        filename: 'attendance_${DateTime.now().millisecondsSinceEpoch}.jpg',
      ),
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'liveness': livenessData.toString().replaceAll('{', '{"').replaceAll(': ', '": ').replaceAll(', ', ', "'),
      'device_info': deviceInfo?.toString() ?? '{}',
    });

    // Send liveness as proper JSON
    formData.fields.removeWhere((entry) => entry.key == 'liveness');
    formData.fields.add(MapEntry(
      'liveness',
      _toJson(livenessData),
    ));

    if (deviceInfo != null) {
      formData.fields.removeWhere((entry) => entry.key == 'device_info');
      formData.fields.add(MapEntry('device_info', _toJson(deviceInfo)));
    }

    final response = await _dio.post('/attendance', data: formData);
    return AttendanceResult.fromJson(response.data);
  }

  /// Get attendance history.
  Future<List<Map<String, dynamic>>> getAttendanceHistory({
    int limit = 30,
    int offset = 0,
  }) async {
    final response = await _dio.get('/attendance/history', queryParameters: {
      'limit': limit,
      'offset': offset,
    });
    return List<Map<String, dynamic>>.from(response.data['data'] ?? []);
  }

  /// Convert map to JSON string manually to avoid import issues.
  String _toJson(Map<String, dynamic> map) {
    final entries = map.entries.map((e) {
      final value = e.value;
      if (value is String) {
        return '"${e.key}":"$value"';
      } else {
        return '"${e.key}":$value';
      }
    }).join(',');
    return '{$entries}';
  }
}
