/// Attendance result model — maps the backend response.
class AttendanceResult {
  final bool success;
  final String status; // 'valid', 'rejected', 'suspicious'
  final int? attendanceId;
  final FaceDetail? face;
  final LivenessDetail? liveness;
  final GpsDetail? gps;
  final IpDetail? ip;
  final String? rejectionReason;

  AttendanceResult({
    required this.success,
    required this.status,
    this.attendanceId,
    this.face,
    this.liveness,
    this.gps,
    this.ip,
    this.rejectionReason,
  });

  factory AttendanceResult.fromJson(Map<String, dynamic> json) {
    final details = json['details'] as Map<String, dynamic>?;
    return AttendanceResult(
      success: json['success'] ?? false,
      status: json['status'] ?? 'unknown',
      attendanceId: json['attendance_id'],
      face: details?['face'] != null
          ? FaceDetail.fromJson(details!['face'])
          : null,
      liveness: details?['liveness'] != null
          ? LivenessDetail.fromJson(details!['liveness'])
          : null,
      gps: details?['gps'] != null
          ? GpsDetail.fromJson(details!['gps'])
          : null,
      ip: details?['ip'] != null
          ? IpDetail.fromJson(details!['ip'])
          : null,
      rejectionReason: json['rejection_reason'],
    );
  }

  bool get isValid => status == 'valid';
  bool get isSuspicious => status == 'suspicious';
  bool get isRejected => status == 'rejected';
}

class FaceDetail {
  final double score;
  final double threshold;
  final bool passed;
  final double quality;

  FaceDetail({
    required this.score,
    required this.threshold,
    required this.passed,
    required this.quality,
  });

  factory FaceDetail.fromJson(Map<String, dynamic> json) {
    return FaceDetail(
      score: (json['score'] ?? 0).toDouble(),
      threshold: (json['threshold'] ?? 0.8).toDouble(),
      passed: json['passed'] ?? false,
      quality: (json['quality'] ?? 0).toDouble(),
    );
  }
}

class LivenessDetail {
  final bool passed;

  LivenessDetail({required this.passed});

  factory LivenessDetail.fromJson(Map<String, dynamic> json) {
    return LivenessDetail(passed: json['passed'] ?? false);
  }
}

class GpsDetail {
  final double? distance;
  final double? maxRadius;
  final bool passed;

  GpsDetail({this.distance, this.maxRadius, required this.passed});

  factory GpsDetail.fromJson(Map<String, dynamic> json) {
    return GpsDetail(
      distance: (json['distance'] ?? 0).toDouble(),
      maxRadius: (json['maxRadius'] ?? 100).toDouble(),
      passed: json['passed'] ?? false,
    );
  }
}

class IpDetail {
  final bool mismatch;
  final double? distanceKm;

  IpDetail({required this.mismatch, this.distanceKm});

  factory IpDetail.fromJson(Map<String, dynamic> json) {
    return IpDetail(
      mismatch: json['mismatch'] ?? false,
      distanceKm: json['distanceKm']?.toDouble(),
    );
  }
}
