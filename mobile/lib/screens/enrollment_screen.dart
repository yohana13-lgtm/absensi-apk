import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../services/camera_service.dart';
import '../services/api_service.dart';
import '../config/app_config.dart';

/// Enrollment screen — capture 3-5 face images and upload for enrollment.
class EnrollmentScreen extends StatefulWidget {
  const EnrollmentScreen({super.key});

  @override
  State<EnrollmentScreen> createState() => _EnrollmentScreenState();
}

class _EnrollmentScreenState extends State<EnrollmentScreen> {
  final CameraService _cameraService = CameraService();
  final ApiService _apiService = ApiService();

  final List<File> _capturedImages = [];
  bool _isInitialized = false;
  bool _isSubmitting = false;
  String _statusMessage = 'Mempersiapkan kamera...';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      await _cameraService.initialize();
      setState(() {
        _isInitialized = true;
        _statusMessage =
            'Ambil ${AppConfig.minEnrollImages}-${AppConfig.maxEnrollImages} foto wajah dari sudut berbeda';
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal membuka kamera: $e';
      });
    }
  }

  Future<void> _capturePhoto() async {
    if (_capturedImages.length >= AppConfig.maxEnrollImages) return;

    try {
      final bytes = await _cameraService.captureImage();

      // Save to temp file
      final tempDir = Directory.systemTemp;
      final file = File(
        '${tempDir.path}/enroll_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await file.writeAsBytes(bytes);

      setState(() {
        _capturedImages.add(file);
        _statusMessage =
            'Foto ${_capturedImages.length}/${AppConfig.maxEnrollImages} diambil. '
            '${_capturedImages.length < AppConfig.minEnrollImages ? "Ambil ${AppConfig.minEnrollImages - _capturedImages.length} lagi" : "Bisa submit atau ambil lagi"}';
      });

      // Re-initialize camera stream after capture
      await _cameraService.initialize();
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal mengambil foto: $e';
      });
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _capturedImages.removeAt(index);
    });
  }

  Future<void> _submitEnrollment() async {
    if (_capturedImages.length < AppConfig.minEnrollImages) {
      setState(() {
        _errorMessage =
            'Minimal ${AppConfig.minEnrollImages} foto diperlukan';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _statusMessage = 'Mengunggah dan memproses wajah...';
      _errorMessage = null;
    });

    try {
      final result = await _apiService.enrollFaces(_capturedImages);

      if (result['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Pendaftaran wajah berhasil! (${result['enrolled_count']} embedding tersimpan)',
              ),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        setState(() {
          _errorMessage = result['error'] ?? 'Pendaftaran gagal';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal mengirim: $e';
      });
    } finally {
      setState(() {
        _isSubmitting = false;
        _statusMessage =
            'Ambil ${AppConfig.minEnrollImages}-${AppConfig.maxEnrollImages} foto wajah';
      });
    }
  }

  @override
  void dispose() {
    _cameraService.dispose();
    // Clean up temp files
    for (final file in _capturedImages) {
      file.deleteSync(recursive: false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E21),
      appBar: AppBar(
        title: const Text('Pendaftaran Wajah'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Camera preview
            Expanded(
              flex: 2,
              child: _buildCameraSection(),
            ),

            // Captured photos grid
            SizedBox(
              height: 100,
              child: _buildPhotoStrip(),
            ),

            // Controls
            _buildControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraSection() {
    if (!_isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.blueAccent),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          alignment: Alignment.center,
          children: [
            CameraPreview(_cameraService.controller!),
            // Face guide
            Container(
              width: 200,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white54, width: 2),
                borderRadius: BorderRadius.circular(110),
              ),
            ),
            // Photo count
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_capturedImages.length}/${AppConfig.maxEnrollImages}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoStrip() {
    if (_capturedImages.isEmpty) {
      return Center(
        child: Text(
          'Belum ada foto',
          style: TextStyle(color: Colors.white38, fontSize: 14),
        ),
      );
    }

    return ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _capturedImages.length,
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  _capturedImages[index],
                  width: 80,
                  height: 80,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: GestureDetector(
                  onTap: () => _removePhoto(index),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControls() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1F36),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Status message
          Text(
            _errorMessage ?? _statusMessage,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _errorMessage != null ? Colors.redAccent : Colors.white70,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),

          // Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Capture button
              if (_capturedImages.length < AppConfig.maxEnrollImages && !_isSubmitting)
                ElevatedButton.icon(
                  onPressed: _capturePhoto,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Ambil Foto'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),

              // Submit button
              if (_capturedImages.length >= AppConfig.minEnrollImages)
                ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _submitEnrollment,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check),
                  label: Text(_isSubmitting ? 'Memproses...' : 'Daftarkan'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.greenAccent.shade700,
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
