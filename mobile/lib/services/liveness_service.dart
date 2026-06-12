import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../config/app_config.dart';

/// Liveness detection states.
enum LivenessChallenge {
  idle,
  blink,
  smile,
  headTurn,
  complete,
  failed,
}

/// Liveness detection result.
class LivenessResult {
  final bool blink;
  final bool smile;
  final bool headTurn;
  final bool passed;

  LivenessResult({
    required this.blink,
    required this.smile,
    required this.headTurn,
  }) : passed = blink && (smile || headTurn);

  Map<String, bool> toJson() => {
        'blink': blink,
        'smile': smile,
        'headTurn': headTurn,
      };
}

/// Liveness detection service using Google ML Kit.
/// Implements challenge-response: blink → smile → head turn.
class LivenessService {
  final FaceDetector _faceDetector;

  // Challenge state
  LivenessChallenge _currentChallenge = LivenessChallenge.idle;
  LivenessChallenge get currentChallenge => _currentChallenge;

  // Detection counters (require consecutive frames for confirmation)
  int _blinkFrames = 0;
  int _smileFrames = 0;
  int _headTurnFrames = 0;

  // Results
  bool _blinkDetected = false;
  bool _smileDetected = false;
  bool _headTurnDetected = false;
  bool _facePresent = false;
  int _noFaceFrames = 0;

  // Callbacks
  Function(LivenessChallenge challenge, String message)? onChallengeChanged;
  Function(LivenessResult result)? onComplete;
  Function(String error)? onError;

  LivenessService()
      : _faceDetector = FaceDetector(
          options: FaceDetectorOptions(
            enableClassification: true, // Smile & eye open probability
            enableTracking: true,
            enableLandmarks: true,
            performanceMode: FaceDetectorMode.fast,
            minFaceSize: 0.25,
          ),
        );

  /// Start the liveness challenge sequence.
  void startChallenge() {
    _resetState();
    _currentChallenge = LivenessChallenge.blink;
    onChallengeChanged?.call(_currentChallenge, 'Silakan berkedip (Blink your eyes)');
  }

  /// Process a camera frame for face detection and liveness checks.
  Future<void> processFrame(InputImage inputImage) async {
    try {
      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        _facePresent = false;
        _noFaceFrames++;

        // Too many frames without face = error
        if (_noFaceFrames > 30) {
          _currentChallenge = LivenessChallenge.failed;
          onError?.call('Wajah tidak terdeteksi. Pastikan wajah terlihat jelas.');
        }
        return;
      }

      if (faces.length > 1) {
        onError?.call('Terdeteksi lebih dari satu wajah. Pastikan hanya ada satu wajah.');
        return;
      }

      _facePresent = true;
      _noFaceFrames = 0;

      final face = faces.first;
      _processChallenge(face);
    } catch (e) {
      // Silently handle processing errors (frame drops are normal)
    }
  }

  /// Process current challenge against detected face.
  void _processChallenge(Face face) {
    switch (_currentChallenge) {
      case LivenessChallenge.blink:
        _checkBlink(face);
        break;
      case LivenessChallenge.smile:
        _checkSmile(face);
        break;
      case LivenessChallenge.headTurn:
        _checkHeadTurn(face);
        break;
      default:
        break;
    }
  }

  /// Check for blink: both eyes closed simultaneously.
  void _checkBlink(Face face) {
    final leftEyeOpen = face.leftEyeOpenProbability ?? 1.0;
    final rightEyeOpen = face.rightEyeOpenProbability ?? 1.0;

    if (leftEyeOpen < AppConfig.blinkThreshold &&
        rightEyeOpen < AppConfig.blinkThreshold) {
      _blinkFrames++;
    } else {
      // Reset only if we haven't confirmed yet
      if (_blinkFrames > 0 && _blinkFrames < AppConfig.minFramesPerChallenge) {
        _blinkFrames = 0;
      }
    }

    if (_blinkFrames >= AppConfig.minFramesPerChallenge) {
      _blinkDetected = true;
      _currentChallenge = LivenessChallenge.smile;
      onChallengeChanged?.call(
        _currentChallenge,
        'Berkedip terdeteksi ✓\nSekarang tersenyum (Smile)',
      );
    }
  }

  /// Check for smile.
  void _checkSmile(Face face) {
    final smileProb = face.smilingProbability ?? 0.0;

    if (smileProb > AppConfig.smileThreshold) {
      _smileFrames++;
    } else {
      if (_smileFrames > 0 && _smileFrames < AppConfig.minFramesPerChallenge) {
        _smileFrames = 0;
      }
    }

    if (_smileFrames >= AppConfig.minFramesPerChallenge) {
      _smileDetected = true;
      _currentChallenge = LivenessChallenge.headTurn;
      onChallengeChanged?.call(
        _currentChallenge,
        'Senyum terdeteksi ✓\nSekarang tolehkan kepala (Turn head left/right)',
      );
    }
  }

  /// Check for head turn (left or right).
  void _checkHeadTurn(Face face) {
    final headYAngle = face.headEulerAngleY ?? 0.0;

    if (headYAngle.abs() > AppConfig.headTurnThreshold) {
      _headTurnFrames++;
    } else {
      if (_headTurnFrames > 0 && _headTurnFrames < AppConfig.minFramesPerChallenge) {
        _headTurnFrames = 0;
      }
    }

    if (_headTurnFrames >= AppConfig.minFramesPerChallenge) {
      _headTurnDetected = true;
      _currentChallenge = LivenessChallenge.complete;

      final result = LivenessResult(
        blink: _blinkDetected,
        smile: _smileDetected,
        headTurn: _headTurnDetected,
      );

      onChallengeChanged?.call(
        _currentChallenge,
        'Semua tantangan selesai ✓',
      );
      onComplete?.call(result);
    }
  }

  /// Reset all state for a new challenge sequence.
  void _resetState() {
    _currentChallenge = LivenessChallenge.idle;
    _blinkFrames = 0;
    _smileFrames = 0;
    _headTurnFrames = 0;
    _blinkDetected = false;
    _smileDetected = false;
    _headTurnDetected = false;
    _facePresent = false;
    _noFaceFrames = 0;
  }

  /// Whether a face is currently visible.
  bool get isFacePresent => _facePresent;

  /// Whether the full challenge is complete.
  bool get isComplete => _currentChallenge == LivenessChallenge.complete;

  /// Dispose ML Kit resources.
  void dispose() {
    _faceDetector.close();
  }
}
