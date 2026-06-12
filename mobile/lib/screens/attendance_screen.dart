import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../services/camera_service.dart';
import '../services/liveness_service.dart';
import '../services/location_service.dart';
import '../services/api_service.dart';
import '../config/app_config.dart';
import '../models/attendance_result.dart';
import 'enrollment_screen.dart';

/// Attendance screen — full pipeline:
/// Camera → Liveness Challenge → Photo Capture → GPS → Submit → Result
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final CameraService _cameraService = CameraService();
  final LivenessService _livenessService = LivenessService();
  final LocationService _locationService = LocationService();
  final ApiService _apiService = ApiService();

  // State
  _AttendanceStep _currentStep = _AttendanceStep.initializing;
  String _statusMessage = 'Mempersiapkan kamera...';
  String _challengeMessage = '';
  LivenessResult? _livenessResult;
  AttendanceResult? _attendanceResult;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      // Check enrollment status first before opening camera
      await _checkEnrollmentStatus();
    } catch (e) {
      setState(() {
        _currentStep = _AttendanceStep.error;
        _errorMessage = 'Gagal memeriksa status pendaftaran: $e';
      });
    }
  }

  Future<void> _checkEnrollmentStatus() async {
    try {
      final profile = await _apiService.getProfile();
      final user = profile['user'] as Map<String, dynamic>?;
      final isEnrolled = user?['isEnrolled'] ?? false;

      if (!isEnrolled && mounted) {
        // Show dialog and go back
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF1A1F36),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
                SizedBox(width: 10),
                Text('Wajah Belum Didaftarkan',
                    style: TextStyle(color: Colors.white, fontSize: 16)),
              ],
            ),
            content: const Text(
              'Kamu belum mendaftarkan wajah. '  
              'Silakan daftar wajah terlebih dahulu sebelum melakukan absensi.',
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal', style: TextStyle(color: Colors.white38)),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context); // back to home
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const EnrollmentScreen()),
                  );
                },
                icon: const Icon(Icons.person_add),
                label: const Text('Daftarkan Wajah'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        );
        return;
      }

      // Enrolled — proceed to open camera
      await _cameraService.initialize();
      setState(() {
        _currentStep = _AttendanceStep.ready;
        _statusMessage = 'Kamera siap. Tekan tombol untuk mulai.';
      });
    } catch (e) {
      // If profile check fails (network etc), still allow but show warning
      await _cameraService.initialize();
      setState(() {
        _currentStep = _AttendanceStep.ready;
        _statusMessage = 'Kamera siap. Tekan tombol untuk mulai.';
      });
    }
  }

  /// Start the liveness challenge.
  void _startLivenessChallenge() {
    setState(() {
      _currentStep = _AttendanceStep.liveness;
      _statusMessage = 'Liveness detection...';
    });

    // Setup callbacks
    _livenessService.onChallengeChanged = (challenge, message) {
      setState(() {
        _challengeMessage = message;
      });
    };

    _livenessService.onComplete = (result) async {
      _livenessResult = result;
      await _captureAndSubmit();
    };

    _livenessService.onError = (error) {
      setState(() {
        _currentStep = _AttendanceStep.error;
        _errorMessage = error;
      });
    };

    // Start challenge
    _livenessService.startChallenge();

    // Start camera stream for face processing
    _cameraService.startImageStream((inputImage) {
      _livenessService.processFrame(inputImage);
    });

    // Set timeout
    Future.delayed(Duration(seconds: AppConfig.livenessTimeoutSeconds), () {
      if (!_livenessService.isComplete && mounted) {
        _cameraService.stopImageStream();
        setState(() {
          _currentStep = _AttendanceStep.error;
          _errorMessage = 'Waktu habis. Silakan coba lagi.';
        });
      }
    });
  }

  /// Capture photo, get GPS, and submit to backend.
  Future<void> _captureAndSubmit() async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _currentStep = _AttendanceStep.capturing;
      _statusMessage = 'Mengambil foto...';
    });

    try {
      // 1. Capture photo
      final imageBytes = await _cameraService.captureImage();

      setState(() {
        _statusMessage = 'Mengambil lokasi GPS...';
      });

      // 2. Get GPS location
      final position = await _locationService.getCurrentPosition();

      // 3. Client-side GPS validation
      final gpsCheck = _locationService.validateLocation(
        position.latitude,
        position.longitude,
      );

      if (!gpsCheck['valid']) {
        setState(() {
          _currentStep = _AttendanceStep.error;
          _errorMessage =
              'Lokasi di luar jangkauan: ${gpsCheck['distance'].toStringAsFixed(0)}m '
              '(maks ${gpsCheck['maxRadius'].toStringAsFixed(0)}m)';
        });
        return;
      }

      setState(() {
        _statusMessage = 'Mengirim data absensi...';
        _currentStep = _AttendanceStep.submitting;
      });

      // 4. Submit to backend
      final result = await _apiService.submitAttendance(
        imageBytes: imageBytes,
        latitude: position.latitude,
        longitude: position.longitude,
        livenessData: _livenessResult!.toJson(),
        deviceInfo: {
          'platform': 'flutter',
          'timestamp': DateTime.now().toIso8601String(),
        },
      );

      setState(() {
        _attendanceResult = result;
        _currentStep = _AttendanceStep.result;
      });
    } catch (e) {
      setState(() {
        _currentStep = _AttendanceStep.error;
        _errorMessage = 'Gagal mengirim absensi: $e';
      });
    } finally {
      _isSubmitting = false;
    }
  }

  /// Retry from scratch.
  void _retry() {
    _livenessService.dispose();
    setState(() {
      _currentStep = _AttendanceStep.initializing;
      _statusMessage = 'Mempersiapkan kamera...';
      _challengeMessage = '';
      _livenessResult = null;
      _attendanceResult = null;
      _errorMessage = null;
    });
    _initializeCamera();
  }

  @override
  void dispose() {
    _cameraService.dispose();
    _livenessService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E21),
      appBar: AppBar(
        title: const Text('Absensi'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Camera Preview
            Expanded(
              flex: 3,
              child: _buildCameraPreview(),
            ),

            // Status & Controls
            Expanded(
              flex: 2,
              child: _buildStatusPanel(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraPreview() {
    if (!_cameraService.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.blueAccent),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Camera feed
          Padding(
            padding: const EdgeInsets.all(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: CameraPreview(_cameraService.controller!),
            ),
          ),

          // Face guide overlay
          if (_currentStep == _AttendanceStep.liveness ||
              _currentStep == _AttendanceStep.ready)
            Container(
              width: 220,
              height: 280,
              decoration: BoxDecoration(
                border: Border.all(
                  color: _currentStep == _AttendanceStep.liveness
                      ? Colors.greenAccent
                      : Colors.white54,
                  width: 3,
                ),
                borderRadius: BorderRadius.circular(120),
              ),
            ),

          // Challenge message overlay
          if (_challengeMessage.isNotEmpty)
            Positioned(
              bottom: 30,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _challengeMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusPanel() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1F36),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
          // Status icon
          _buildStatusIcon(),
          const SizedBox(height: 16),

          // Status message
          Text(
            _getDisplayMessage(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),

          _buildActionButton(),
        ],
      ),
      ),
    );
  }

  Widget _buildStatusIcon() {
    switch (_currentStep) {
      case _AttendanceStep.result:
        if (_attendanceResult?.isValid ?? false) {
          return const Icon(Icons.check_circle, color: Colors.greenAccent, size: 48);
        } else if (_attendanceResult?.isSuspicious ?? false) {
          return const Icon(Icons.warning_amber, color: Colors.orangeAccent, size: 48);
        } else {
          return const Icon(Icons.cancel, color: Colors.redAccent, size: 48);
        }
      case _AttendanceStep.error:
        return const Icon(Icons.error_outline, color: Colors.redAccent, size: 48);
      case _AttendanceStep.submitting:
      case _AttendanceStep.capturing:
        return const SizedBox(
          width: 40,
          height: 40,
          child: CircularProgressIndicator(color: Colors.blueAccent, strokeWidth: 3),
        );
      default:
        return const Icon(Icons.face, color: Colors.blueAccent, size: 48);
    }
  }

  String _getDisplayMessage() {
    switch (_currentStep) {
      case _AttendanceStep.error:
        return _errorMessage ?? 'Terjadi kesalahan';
      case _AttendanceStep.result:
        if (_attendanceResult?.isValid ?? false) {
          return 'Absensi berhasil! ✓\n'
              'Score: ${_attendanceResult?.face?.score.toStringAsFixed(2) ?? "-"}\n'
              'Jarak: ${_attendanceResult?.gps?.distance?.toStringAsFixed(0) ?? "-"}m';
        } else if (_attendanceResult?.isSuspicious ?? false) {
          return 'Absensi tercatat (suspicious)\n${_attendanceResult?.rejectionReason ?? ""}';
        } else {
          return 'Absensi ditolak\n${_attendanceResult?.rejectionReason ?? ""}';
        }
      default:
        return _statusMessage;
    }
  }

  Widget _buildActionButton() {
    switch (_currentStep) {
      case _AttendanceStep.ready:
        return ElevatedButton.icon(
          onPressed: _startLivenessChallenge,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Mulai Absensi'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blueAccent,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        );
      case _AttendanceStep.error:
      case _AttendanceStep.result:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_currentStep == _AttendanceStep.error)
              ElevatedButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orangeAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            if (_currentStep == _AttendanceStep.result)
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.home),
                label: const Text('Kembali'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

/// Internal steps of the attendance flow.
enum _AttendanceStep {
  initializing,
  ready,
  liveness,
  capturing,
  submitting,
  result,
  error,
}
