import 'dart:typed_data';
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Camera service — manages camera lifecycle and image stream processing.
class CameraService {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isProcessing = false;

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;

  /// Initialize the front-facing camera.
  Future<void> initialize() async {
    _cameras = await availableCameras();

    // Find front camera
    final frontCamera = _cameras!.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => throw CameraException(
        'no_front_camera',
        'No front camera available on this device.',
      ),
    );

    _controller = CameraController(
      frontCamera,
      ResolutionPreset.medium, // Balance quality vs performance
      enableAudio: false,
      imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.nv21,
    );

    await _controller!.initialize();
  }

  /// Start processing camera image stream for face/liveness detection.
  /// Calls [onFrame] with each InputImage for ML Kit processing.
  void startImageStream(Function(InputImage) onFrame) {
    if (_controller == null || !isInitialized) return;

    _controller!.startImageStream((CameraImage image) {
      // Skip if still processing previous frame
      if (_isProcessing) return;
      _isProcessing = true;

      try {
        final inputImage = _convertCameraImage(image);
        if (inputImage != null) {
          onFrame(inputImage);
        }
      } finally {
        _isProcessing = false;
      }
    });
  }

  /// Stop the image stream.
  Future<void> stopImageStream() async {
    if (_controller != null && _controller!.value.isStreamingImages) {
      await _controller!.stopImageStream();
    }
  }

  /// Capture a single photo and return as bytes.
  Future<Uint8List> captureImage() async {
    if (_controller == null || !isInitialized) {
      throw CameraException('not_initialized', 'Camera is not initialized.');
    }

    // Stop image stream before capturing
    await stopImageStream();

    // Small delay for camera to stabilize
    await Future.delayed(const Duration(milliseconds: 200));

    final XFile photo = await _controller!.takePicture();
    return await photo.readAsBytes();
  }

  /// Convert CameraImage to InputImage for ML Kit.
  InputImage? _convertCameraImage(CameraImage image) {
    final camera = _cameras?.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
    );
    if (camera == null) return null;

    final rotation = InputImageRotationValue.fromRawValue(
      camera.sensorOrientation,
    );
    if (rotation == null) return null;

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;

    // NV21 / BGRA8888 plane
    if (image.planes.isEmpty) return null;

    return InputImage.fromBytes(
      bytes: image.planes.first.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  /// Dispose camera resources.
  Future<void> dispose() async {
    await stopImageStream();
    await _controller?.dispose();
    _controller = null;
  }
}