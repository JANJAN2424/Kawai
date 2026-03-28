import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

enum _AiKamScreenPhase { initializing, ready, permissionRequired, error }

class _PredictionEntry {
  const _PredictionEntry({required this.label, required this.confidence});

  final String label;
  final double confidence;

  String get displayLabel => label.toUpperCase();
}

class _FrameQuality {
  const _FrameQuality({required this.averageLuma});

  final double averageLuma;
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const borderRadius = 28.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: colorScheme.surface.withOpacity(0.14),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: Colors.white.withOpacity(0.16)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.18),
                blurRadius: 30,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    super.key,
    required this.icon,
    required this.label,
    required this.accentColor,
  });

  final IconData icon;
  final String label;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.28),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accentColor.withOpacity(0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: accentColor),
          const SizedBox(width: 8),
          Text(
            label,
            style: textTheme.labelLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PredictionBar extends StatelessWidget {
  const _PredictionBar({required this.prediction, required this.accentColor});

  final _PredictionEntry prediction;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                prediction.displayLabel,
                style: textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${(prediction.confidence * 100).toStringAsFixed(0)}%',
              style: textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: 0,
            end: prediction.confidence.clamp(0.0, 1.0).toDouble(),
          ),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: value,
                minHeight: 10,
                backgroundColor: Colors.white.withOpacity(0.12),
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            );
          },
        ),
      ],
    );
  }
}

class AIKamScreen extends StatefulWidget {
  const AIKamScreen({super.key});

  @override
  State<AIKamScreen> createState() => _AIKamScreenState();
}

class _AIKamScreenState extends State<AIKamScreen> {
  static const String _modelPath = 'assets/model_unquant.tflite';
  static const String _labelsPath = 'assets/labels.txt';
  static const double _imageMean = 127.5;
  static const double _imageStd = 127.5;
  static const double _predictionListThreshold = 0.10;
  static const double _displayPredictionThreshold = 0.25;
  static const double _stablePredictionThreshold = 0.55;
  static const double _predictionLockThreshold = 0.85;
  static const double _nothingConfidenceThreshold = 0.55;
  static const double _nothingDominanceMargin = 0.12;
  static const double _lowLightLumaThreshold = 72.0;
  static const int _numResults = 3;
  static const int _stableWindowSize = 4;
  static const int _requiredStableMatches = 3;
  static const int _frameQualitySampleStride = 12;
  static const ResolutionPreset _cameraResolution = ResolutionPreset.medium;
  static const Duration _minimumInferenceInterval = Duration(milliseconds: 220);
  static const Duration _predictionHoldDuration = Duration(seconds: 2);
  static const Offset _autoMeteringPoint = Offset(0.5, 0.5);

  final List<_PredictionEntry> _recentLetterPredictions = <_PredictionEntry>[];

  CameraController? _cameraController;
  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;
  List<CameraDescription> _availableCameras = <CameraDescription>[];

  List<String> _labels = <String>[];
  TensorType? _inputType;
  TensorType? _outputType;
  int _inputWidth = 0;
  int _inputHeight = 0;
  int _inputChannels = 0;
  int _outputElementCount = 0;
  int _cameraRotationDegrees = 0;
  bool _mirrorCurrentCameraInput = true;
  CameraLensDirection _preferredLensDirection = CameraLensDirection.front;

  Float32List? _floatInputBuffer;
  Uint8List? _uint8InputBuffer;
  Float32List? _floatOutputBuffer;
  Uint8List? _uint8OutputBuffer;

  bool _isInterpreterReady = false;
  bool _isPredicting = false;
  bool _isSwitchingCamera = false;
  bool _isDisposed = false;
  bool _isPermissionPermanentlyDenied = false;
  DateTime? _lastInferenceStartedAt;
  Timer? _predictionLockTimer;
  _PredictionEntry? _lockedPrediction;
  // Invalidate stale camera callbacks when the controller is recreated.
  int _cameraSessionId = 0;
  _AiKamScreenPhase _screenPhase = _AiKamScreenPhase.initializing;
  int _smoothedInferenceMillis = 0;

  String _statusMessage = 'Initializing hand sign detector...';
  String _detectedGesture = '--';
  List<_PredictionEntry> _latestPredictions = const <_PredictionEntry>[];
  bool _isLowLight = false;
  final bool _mirrorFrontCameraInput = true;

  bool get _isPredictionLocked => _lockedPrediction != null;

  String get _previewQualityLabel =>
      _cameraResolution == ResolutionPreset.medium
      ? 'Balanced HD'
      : _cameraResolution == ResolutionPreset.high
      ? 'HD Preview'
      : 'Clear Preview';

  String get _modeLabel =>
      _isPredictionLocked ? 'Locked' : (_isPredicting ? 'Scanning' : 'Live');

  String get _cameraLabel =>
      _preferredLensDirection == CameraLensDirection.front
      ? 'Front Camera'
      : 'Back Camera';

  String get _lightingLabel => _isLowLight ? 'Low Light' : 'Lighting OK';

  String get _latencyLabel => _smoothedInferenceMillis <= 0
      ? 'Warming Up'
      : '$_smoothedInferenceMillis ms';

  Duration get _effectiveInferenceInterval {
    if (_smoothedInferenceMillis <= 0) {
      return _minimumInferenceInterval;
    }

    final adaptiveMillis = math.min(
      420,
      math.max(
        _minimumInferenceInterval.inMilliseconds,
        _smoothedInferenceMillis + 40,
      ),
    );
    return Duration(milliseconds: adaptiveMillis);
  }

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    _mutateState(() {
      _screenPhase = _AiKamScreenPhase.initializing;
      _isSwitchingCamera = true;
      _statusMessage = 'Initializing hand sign detector...';
    });

    try {
      final permissionStatus = await _requestCameraPermission();
      if (!permissionStatus.isGranted) {
        _mutateState(() {
          _screenPhase = _AiKamScreenPhase.permissionRequired;
          _isPermissionPermanentlyDenied = permissionStatus.isPermanentlyDenied;
          _isSwitchingCamera = false;
          _statusMessage = permissionStatus.isPermanentlyDenied
              ? 'Camera access is permanently denied. Open Settings to enable it.'
              : 'Camera permission is required to detect hand signs.';
        });
        return;
      }

      _isPermissionPermanentlyDenied = false;
      await _loadModelAndLabels();
      await _initializeCamera();
      if (_isDisposed) {
        return;
      }

      _mutateState(() {
        _screenPhase = _AiKamScreenPhase.ready;
        _isSwitchingCamera = false;
        _statusMessage = 'Center your hand and hold the sign steady.';
      });
    } catch (e, stackTrace) {
      debugPrint('AI Kam initialization error: $e\n$stackTrace');
      if (_isDisposed) {
        return;
      }

      _mutateState(() {
        _screenPhase = _AiKamScreenPhase.error;
        _isSwitchingCamera = false;
        _statusMessage = 'Failed to initialize hand sign detection.';
      });
    }
  }

  Future<PermissionStatus> _requestCameraPermission() async {
    final currentStatus = await Permission.camera.status;
    if (currentStatus.isGranted) {
      return currentStatus;
    }

    return Permission.camera.request();
  }

  Future<void> _loadModelAndLabels() async {
    if (_isInterpreterReady) {
      return;
    }

    final options = InterpreterOptions()
      ..threads = 2
      ..useNnApiForAndroid = true;
    try {
      final interpreter = await Interpreter.fromAsset(
        _modelPath,
        options: options,
      );
      final inputTensor = interpreter.getInputTensor(0);
      final outputTensor = interpreter.getOutputTensor(0);

      final rawLabels = await rootBundle.loadString(_labelsPath);
      final labels = rawLabels
          .split('\n')
          .map(_cleanLabel)
          .where((label) => label.isNotEmpty)
          .toList(growable: false);

      final inputShape = inputTensor.shape;
      if (inputShape.length < 4) {
        throw UnsupportedError(
          'Expected a 4D image input tensor, got $inputShape.',
        );
      }

      _interpreter = interpreter;
      _labels = labels;
      _inputType = inputTensor.type;
      _outputType = outputTensor.type;
      _inputHeight = inputShape[1];
      _inputWidth = inputShape[2];
      _inputChannels = inputShape[3];
      _outputElementCount = outputTensor.shape.fold<int>(
        1,
        (count, dimension) => count * dimension,
      );
      _allocateBuffers();
      _isolateInterpreter = await IsolateInterpreter.create(
        address: interpreter.address,
      );
      _isInterpreterReady = true;
    } finally {
      options.delete();
    }
  }

  void _allocateBuffers() {
    final inputElementCount = _inputWidth * _inputHeight * _inputChannels;

    if (_inputType == TensorType.float32) {
      _floatInputBuffer = Float32List(inputElementCount);
      _uint8InputBuffer = null;
    } else {
      _uint8InputBuffer = Uint8List(inputElementCount);
      _floatInputBuffer = null;
    }

    if (_outputType == TensorType.float32) {
      _floatOutputBuffer = Float32List(_outputElementCount);
      _uint8OutputBuffer = null;
    } else {
      _uint8OutputBuffer = Uint8List(_outputElementCount);
      _floatOutputBuffer = null;
    }
  }

  Future<void> _initializeCamera() async {
    if (_availableCameras.isEmpty) {
      _availableCameras = await availableCameras();
    }

    if (_availableCameras.isEmpty) {
      throw StateError('No camera found on this device.');
    }

    await _startCamera(_preferredLensDirection);
  }

  Future<void> _startCamera(CameraLensDirection lensDirection) async {
    final selectedCamera = _availableCameras.firstWhere(
      (camera) => camera.lensDirection == lensDirection,
      orElse: () => _availableCameras.first,
    );
    final sessionId = ++_cameraSessionId;
    final previousController = _cameraController;

    _mutateState(() {
      _cameraController = null;
      _isSwitchingCamera = true;
      if (_screenPhase != _AiKamScreenPhase.initializing) {
        _statusMessage = 'Preparing camera preview...';
      }
    });

    await _disposeCameraController(previousController);

    final controller = CameraController(
      selectedCamera,
      _cameraResolution,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    try {
      await controller.initialize();
      if (!_isCameraSessionActive(sessionId)) {
        await _disposeCameraController(controller);
        return;
      }

      await _configureCamera(controller);
      if (!_isCameraSessionActive(sessionId)) {
        await _disposeCameraController(controller);
        return;
      }

      _cameraRotationDegrees = controller.description.sensorOrientation % 360;
      _mirrorCurrentCameraInput =
          controller.description.lensDirection == CameraLensDirection.front &&
          _mirrorFrontCameraInput;

      await controller.startImageStream(
        (CameraImage image) => _processCameraImage(image, sessionId),
      );
      if (!_isCameraSessionActive(sessionId)) {
        await _disposeCameraController(controller);
        return;
      }

      _releasePredictionLock();
      _recentLetterPredictions.clear();
      _mutateState(() {
        _cameraController = controller;
        _preferredLensDirection = selectedCamera.lensDirection;
        _screenPhase = _AiKamScreenPhase.ready;
        _isSwitchingCamera = false;
        _lastInferenceStartedAt = null;
        _latestPredictions = const <_PredictionEntry>[];
        _detectedGesture = '--';
        _isLowLight = false;
        _smoothedInferenceMillis = 0;
      });
    } catch (e, stackTrace) {
      debugPrint('AI Kam camera start error: $e\n$stackTrace');
      await _disposeCameraController(controller);
      if (!_isCameraSessionActive(sessionId)) {
        return;
      }

      _mutateState(() {
        _cameraController = null;
        _screenPhase = _AiKamScreenPhase.error;
        _isSwitchingCamera = false;
        _statusMessage = 'Unable to start the camera preview.';
      });
    }
  }

  Future<void> _disposeCameraController(CameraController? controller) async {
    if (controller == null) {
      return;
    }

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (e, stackTrace) {
      debugPrint('AI Kam stop stream error: $e\n$stackTrace');
    }

    try {
      if (controller.value.isCaptureOrientationLocked) {
        await controller.unlockCaptureOrientation();
      }
    } catch (e, stackTrace) {
      debugPrint('AI Kam unlock orientation error: $e\n$stackTrace');
    }

    try {
      await controller.dispose();
    } catch (e, stackTrace) {
      debugPrint('AI Kam camera dispose error: $e\n$stackTrace');
    }
  }

  Future<void> _configureCamera(CameraController controller) async {
    await _runCameraSetting(
      () => controller.lockCaptureOrientation(DeviceOrientation.portraitUp),
      debugLabel: 'lock capture orientation',
    );
    await _runCameraSetting(
      () => controller.setFocusMode(FocusMode.auto),
      debugLabel: 'set focus mode',
    );
    await _runCameraSetting(
      () => controller.setExposureMode(ExposureMode.auto),
      debugLabel: 'set exposure mode',
    );

    if (controller.value.focusPointSupported) {
      await _runCameraSetting(
        () => controller.setFocusPoint(_autoMeteringPoint),
        debugLabel: 'set focus point',
      );
    }

    if (controller.value.exposurePointSupported) {
      await _runCameraSetting(
        () => controller.setExposurePoint(_autoMeteringPoint),
        debugLabel: 'set exposure point',
      );
    }
  }

  Future<void> _runCameraSetting(
    Future<void> Function() action, {
    required String debugLabel,
  }) async {
    try {
      await action();
    } on CameraException catch (e, stackTrace) {
      debugPrint('AI Kam camera setting failed ($debugLabel): $e\n$stackTrace');
    }
  }

  Future<void> _toggleCamera() async {
    if (_isSwitchingCamera) {
      return;
    }

    if (_availableCameras.length < 2) {
      _setStatus('Only one camera is available on this device.');
      return;
    }

    final nextLensDirection =
        _preferredLensDirection == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;

    _setStatus('Switching camera...');
    await _startCamera(nextLensDirection);
    if (_isDisposed || _screenPhase != _AiKamScreenPhase.ready) {
      return;
    }

    _setStatus('Using ${_cameraLabel.toLowerCase()}.');
  }

  bool _isCameraSessionActive(int sessionId) {
    return !_isDisposed && sessionId == _cameraSessionId;
  }

  void _processCameraImage(CameraImage image, int sessionId) {
    if (!_isCameraSessionActive(sessionId) ||
        !_isInterpreterReady ||
        _isPredicting ||
        _isPredictionLocked) {
      return;
    }

    final now = DateTime.now();
    final lastInferenceStartedAt = _lastInferenceStartedAt;
    if (lastInferenceStartedAt != null &&
        now.difference(lastInferenceStartedAt) < _effectiveInferenceInterval) {
      return;
    }

    _lastInferenceStartedAt = now;
    unawaited(_runInferenceOnFrame(image, sessionId));
  }

  Future<void> _runInferenceOnFrame(CameraImage image, int sessionId) async {
    if (_interpreter == null ||
        !_isInterpreterReady ||
        !_isCameraSessionActive(sessionId)) {
      return;
    }

    _isPredicting = true;
    final stopwatch = Stopwatch()..start();

    try {
      final frameQuality = _analyzeFrameQuality(image);
      final preparedImage = _prepareImage(image: image);
      if (!_isCameraSessionActive(sessionId)) {
        return;
      }

      final predictions = await _runModelOnPreparedImage(
        preparedImage: preparedImage,
      );
      if (!_isCameraSessionActive(sessionId)) {
        return;
      }

      final topPrediction = _topPrediction(predictions);
      final livePrediction = _bestGesturePrediction(predictions);
      final detectedGesture = _resolveStableGesture(livePrediction);

      if (_shouldLockPrediction(
        livePrediction: livePrediction,
        detectedGesture: detectedGesture,
      )) {
        _lockPrediction(prediction: livePrediction!, predictions: predictions);
        return;
      }

      final statusMessage = _buildStatusMessage(
        topPrediction: topPrediction,
        livePrediction: livePrediction,
        detectedGesture: detectedGesture,
        isLowLight: frameQuality.averageLuma < _lowLightLumaThreshold,
      );

      _updateUiState(
        detectedGesture: detectedGesture,
        predictions: predictions,
        statusMessage: statusMessage,
        isLowLight: frameQuality.averageLuma < _lowLightLumaThreshold,
      );
    } catch (e, stackTrace) {
      debugPrint('AI Kam inference error: $e\n$stackTrace');
      if (_isCameraSessionActive(sessionId)) {
        _setStatus('Unable to process camera frames for hand sign detection.');
      }
    } finally {
      stopwatch.stop();
      _recordInferenceDuration(stopwatch.elapsedMilliseconds);
      _isPredicting = false;
    }
  }

  img.Image _prepareImage({required CameraImage image}) {
    final rgbImage = _convertCameraImageToRgb(image);
    final rotatedImage = _cameraRotationDegrees == 0
        ? rgbImage
        : img.copyRotate(rgbImage, angle: _cameraRotationDegrees);
    final normalizedImage = _mirrorCurrentCameraInput
        ? img.flipHorizontal(rotatedImage)
        : rotatedImage;

    if (_inputWidth == _inputHeight) {
      return img.copyResizeCropSquare(
        normalizedImage,
        size: _inputWidth,
        interpolation: img.Interpolation.linear,
      );
    }

    return img.copyResize(
      normalizedImage,
      width: _inputWidth,
      height: _inputHeight,
      interpolation: img.Interpolation.linear,
    );
  }

  Future<List<_PredictionEntry>> _runModelOnPreparedImage({
    required img.Image preparedImage,
  }) async {
    final isolateInterpreter = _isolateInterpreter;
    if (isolateInterpreter == null) {
      return const <_PredictionEntry>[];
    }

    final input = _buildInterpreterInput(preparedImage);
    final output = _createOutputBuffer();
    await isolateInterpreter.run(input, output);
    return _extractPredictionsFromBuffer();
  }

  ByteBuffer _buildInterpreterInput(img.Image image) {
    final rgbBytes = image.getBytes(order: img.ChannelOrder.rgb);

    if (_inputType == TensorType.float32) {
      final floatBuffer = _floatInputBuffer!;
      var sourceIndex = 0;
      var targetIndex = 0;

      if (_inputChannels == 1) {
        while (sourceIndex < rgbBytes.length) {
          final gray =
              (rgbBytes[sourceIndex] +
                  rgbBytes[sourceIndex + 1] +
                  rgbBytes[sourceIndex + 2]) /
              3.0;
          floatBuffer[targetIndex++] = (gray - _imageMean) / _imageStd;
          sourceIndex += 3;
        }
      } else {
        while (sourceIndex < rgbBytes.length) {
          floatBuffer[targetIndex++] =
              (rgbBytes[sourceIndex] - _imageMean) / _imageStd;
          floatBuffer[targetIndex++] =
              (rgbBytes[sourceIndex + 1] - _imageMean) / _imageStd;
          floatBuffer[targetIndex++] =
              (rgbBytes[sourceIndex + 2] - _imageMean) / _imageStd;
          sourceIndex += 3;
        }
      }

      return floatBuffer.buffer;
    }

    final byteBuffer = _uint8InputBuffer!;
    var sourceIndex = 0;
    var targetIndex = 0;
    if (_inputChannels == 1) {
      while (sourceIndex < rgbBytes.length) {
        final gray =
            ((rgbBytes[sourceIndex] +
                        rgbBytes[sourceIndex + 1] +
                        rgbBytes[sourceIndex + 2]) /
                    3.0)
                .round();
        byteBuffer[targetIndex++] = gray;
        sourceIndex += 3;
      }
    } else {
      byteBuffer.setAll(0, rgbBytes);
    }

    return byteBuffer.buffer;
  }

  ByteBuffer _createOutputBuffer() {
    if (_outputType == TensorType.float32) {
      return _floatOutputBuffer!.buffer;
    }

    return _uint8OutputBuffer!.buffer;
  }

  List<_PredictionEntry> _extractPredictionsFromBuffer() {
    var scores = <double>[];
    if (_outputType == TensorType.float32) {
      scores = _floatOutputBuffer!.toList(growable: false);
    } else if (_outputType == TensorType.uint8 ||
        _outputType == TensorType.int8) {
      scores = _uint8OutputBuffer!
          .map((value) => value.toDouble())
          .toList(growable: false);
    }

    if (scores.isEmpty) {
      return const <_PredictionEntry>[];
    }

    final outputTensor = _interpreter?.getOutputTensor(0);
    if (outputTensor != null &&
        (_outputType == TensorType.uint8 || _outputType == TensorType.int8) &&
        outputTensor.params.scale > 0) {
      final scale = outputTensor.params.scale;
      final zeroPoint = outputTensor.params.zeroPoint;
      scores = scores
          .map((value) => (value - zeroPoint) * scale)
          .toList(growable: false);
    }

    scores = _normalizeScores(scores);

    final predictions = List<_PredictionEntry>.generate(
      scores.length,
      (index) => _PredictionEntry(
        label: index < _labels.length ? _labels[index] : 'Class $index',
        confidence: scores[index],
      ),
      growable: false,
    )..sort((left, right) => right.confidence.compareTo(left.confidence));

    return predictions
        .where(
          (prediction) => prediction.confidence >= _predictionListThreshold,
        )
        .take(_numResults)
        .toList(growable: false);
  }

  List<double> _normalizeScores(List<double> scores) {
    if (scores.isEmpty) {
      return scores;
    }

    final allProbabilities = scores.every(
      (score) => score >= 0.0 && score <= 1.0,
    );
    final sum = scores.fold<double>(0.0, (total, score) => total + score);
    if (allProbabilities && sum > 0.9 && sum < 1.1) {
      return scores;
    }

    final maxScore = scores.reduce(math.max);
    final exponentials = scores
        .map((score) => math.exp(score - maxScore))
        .toList(growable: false);
    final exponentialSum = exponentials.fold<double>(
      0.0,
      (total, score) => total + score,
    );
    if (exponentialSum == 0.0) {
      return scores;
    }

    return exponentials
        .map((score) => score / exponentialSum)
        .toList(growable: false);
  }

  _PredictionEntry? _topPrediction(List<_PredictionEntry> predictions) {
    return predictions.isEmpty ? null : predictions.first;
  }

  _PredictionEntry? _bestGesturePrediction(List<_PredictionEntry> predictions) {
    for (final prediction in predictions) {
      if (prediction.displayLabel != 'NOTHING') {
        if (_isNothingPredictionDominant(
          predictions: predictions,
          candidate: prediction,
        )) {
          return null;
        }

        return prediction;
      }
    }

    return null;
  }

  String _resolveStableGesture(_PredictionEntry? livePrediction) {
    if (livePrediction == null ||
        livePrediction.confidence < _displayPredictionThreshold) {
      _recentLetterPredictions.clear();
      return '--';
    }

    _recentLetterPredictions.add(livePrediction);
    if (_recentLetterPredictions.length > _stableWindowSize) {
      _recentLetterPredictions.removeAt(0);
    }

    final strongMatches = _recentLetterPredictions
        .where(
          (prediction) =>
              prediction.label == livePrediction.label &&
              prediction.confidence >= _stablePredictionThreshold,
        )
        .length;

    if (livePrediction.confidence >= _stablePredictionThreshold &&
        strongMatches >= _requiredStableMatches) {
      return livePrediction.displayLabel;
    }

    return '--';
  }

  bool _isNothingPredictionDominant({
    required List<_PredictionEntry> predictions,
    required _PredictionEntry candidate,
  }) {
    _PredictionEntry? nothingPrediction;
    for (final prediction in predictions) {
      if (prediction.displayLabel == 'NOTHING') {
        nothingPrediction = prediction;
        break;
      }
    }

    if (nothingPrediction == null) {
      return false;
    }

    if (nothingPrediction == predictions.first &&
        nothingPrediction.confidence >= _nothingConfidenceThreshold) {
      return true;
    }

    return nothingPrediction.confidence >= _nothingConfidenceThreshold &&
        (nothingPrediction.confidence - candidate.confidence) >=
            _nothingDominanceMargin;
  }

  bool _shouldLockPrediction({
    required _PredictionEntry? livePrediction,
    required String detectedGesture,
  }) {
    if (livePrediction == null || detectedGesture == '--') {
      return false;
    }

    return livePrediction.confidence >= _predictionLockThreshold &&
        detectedGesture == livePrediction.displayLabel;
  }

  void _lockPrediction({
    required _PredictionEntry prediction,
    required List<_PredictionEntry> predictions,
  }) {
    _predictionLockTimer?.cancel();
    _lockedPrediction = prediction;
    _recentLetterPredictions.clear();
    _predictionLockTimer = Timer(
      _predictionHoldDuration,
      _releasePredictionLock,
    );

    _updateUiState(
      detectedGesture: prediction.displayLabel,
      predictions: predictions,
      statusMessage:
          'Locked ${prediction.displayLabel} for ${_predictionHoldDuration.inSeconds}s.',
      isLowLight: _isLowLight,
    );
  }

  void _releasePredictionLock() {
    _predictionLockTimer?.cancel();
    _predictionLockTimer = null;
    _lockedPrediction = null;
    _recentLetterPredictions.clear();
  }

  String _buildStatusMessage({
    required _PredictionEntry? topPrediction,
    required _PredictionEntry? livePrediction,
    required String detectedGesture,
    required bool isLowLight,
  }) {
    if (detectedGesture != '--') {
      return 'Detected hand sign: $detectedGesture';
    }

    if (isLowLight) {
      return 'Lighting is low. Move to a brighter spot and keep your hand centered.';
    }

    if (topPrediction?.displayLabel == 'NOTHING' &&
        topPrediction!.confidence >= _nothingConfidenceThreshold) {
      return 'No hand sign detected. Bring one hand closer and reduce background clutter.';
    }

    if (livePrediction == null ||
        livePrediction.confidence < _displayPredictionThreshold) {
      return 'No confident hand sign detected.';
    }

    return 'Hold ${livePrediction.displayLabel} steady...';
  }

  img.Image _convertCameraImageToRgb(CameraImage image) {
    if (image.planes.length < 3) {
      throw UnsupportedError(
        'Expected YUV420 camera image with 3 planes, got ${image.planes.length}.',
      );
    }

    final width = image.width;
    final height = image.height;
    final rgbImage = img.Image(width: width, height: height);

    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final yBytes = yPlane.bytes;
    final uBytes = uPlane.bytes;
    final vBytes = vPlane.bytes;

    final yRowStride = yPlane.bytesPerRow;
    final uvRowStride = uPlane.bytesPerRow;
    final uvPixelStride = uPlane.bytesPerPixel ?? 1;

    for (var y = 0; y < height; y++) {
      final yRowOffset = y * yRowStride;
      final uvRowOffset = (y >> 1) * uvRowStride;

      for (var x = 0; x < width; x++) {
        final yIndex = yRowOffset + x;
        final uvIndex = uvRowOffset + (x >> 1) * uvPixelStride;

        final yValue = yBytes[yIndex].toDouble();
        final uValue = uBytes[uvIndex].toDouble() - 128.0;
        final vValue = vBytes[uvIndex].toDouble() - 128.0;

        final red = (yValue + 1.402 * vValue).round().clamp(0, 255);
        final green = (yValue - 0.344136 * uValue - 0.714136 * vValue)
            .round()
            .clamp(0, 255);
        final blue = (yValue + 1.772 * uValue).round().clamp(0, 255);

        rgbImage.setPixelRgb(x, y, red, green, blue);
      }
    }

    return rgbImage;
  }

  _FrameQuality _analyzeFrameQuality(CameraImage image) {
    final yPlane = image.planes.first;
    final yBytes = yPlane.bytes;
    final yRowStride = yPlane.bytesPerRow;

    var lumaTotal = 0.0;
    var sampleCount = 0;

    for (var y = 0; y < image.height; y += _frameQualitySampleStride) {
      final yRowOffset = y * yRowStride;
      for (var x = 0; x < image.width; x += _frameQualitySampleStride) {
        lumaTotal += yBytes[yRowOffset + x];
        sampleCount++;
      }
    }

    return _FrameQuality(
      averageLuma: sampleCount == 0 ? 0.0 : lumaTotal / sampleCount,
    );
  }

  String _cleanLabel(String rawLabel) {
    final trimmed = rawLabel.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    return trimmed.replaceFirst(RegExp(r'^\d+\s+'), '').trim();
  }

  Future<void> _retryInitialization() async {
    if (_screenPhase == _AiKamScreenPhase.initializing) {
      return;
    }

    await _initialize();
  }

  Future<void> _openSystemSettings() async {
    final didOpenSettings = await openAppSettings();
    if (!didOpenSettings) {
      _setStatus('Unable to open app settings on this device.');
    }
  }

  void _mutateState(VoidCallback changes) {
    if (_isDisposed) {
      return;
    }

    if (!mounted) {
      changes();
      return;
    }

    setState(changes);
  }

  void _setStatus(String message) {
    if (_statusMessage == message) {
      return;
    }

    _mutateState(() {
      _statusMessage = message;
    });
  }

  void _recordInferenceDuration(int elapsedMilliseconds) {
    if (elapsedMilliseconds <= 0) {
      return;
    }

    if (_smoothedInferenceMillis == 0) {
      _smoothedInferenceMillis = elapsedMilliseconds;
      return;
    }

    final nextDuration =
        ((_smoothedInferenceMillis * 0.7) + (elapsedMilliseconds * 0.3))
            .round();
    if ((_smoothedInferenceMillis - nextDuration).abs() < 4) {
      _smoothedInferenceMillis = nextDuration;
      return;
    }

    _mutateState(() {
      _smoothedInferenceMillis = nextDuration;
    });
  }

  void _updateUiState({
    required String detectedGesture,
    required List<_PredictionEntry> predictions,
    required String statusMessage,
    required bool isLowLight,
  }) {
    if (_detectedGesture == detectedGesture &&
        _statusMessage == statusMessage &&
        _isLowLight == isLowLight &&
        _samePredictions(_latestPredictions, predictions)) {
      return;
    }

    _mutateState(() {
      _detectedGesture = detectedGesture;
      _latestPredictions = List<_PredictionEntry>.unmodifiable(predictions);
      _statusMessage = statusMessage;
      _isLowLight = isLowLight;
    });
  }

  bool _samePredictions(
    List<_PredictionEntry> left,
    List<_PredictionEntry> right,
  ) {
    if (identical(left, right)) {
      return true;
    }

    if (left.length != right.length) {
      return false;
    }

    for (var index = 0; index < left.length; index++) {
      final leftPrediction = left[index];
      final rightPrediction = right[index];
      if (leftPrediction.label != rightPrediction.label ||
          (leftPrediction.confidence - rightPrediction.confidence).abs() >
              0.001) {
        return false;
      }
    }

    return true;
  }

  void _clearPredictions() {
    _releasePredictionLock();
    _recentLetterPredictions.clear();

    _mutateState(() {
      _detectedGesture = '--';
      _latestPredictions = const <_PredictionEntry>[];
      _statusMessage =
          'Prediction view cleared. Point a hand sign at the camera.';
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cameraSessionId++;
    _predictionLockTimer?.cancel();
    final controller = _cameraController;
    _cameraController = null;
    unawaited(_disposeCameraController(controller));

    unawaited(_isolateInterpreter?.close() ?? Future<void>.value());
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;
    final isCameraReady = controller?.value.isInitialized == true;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: const Text('AI Kam'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton.filledTonal(
                onPressed: _isSwitchingCamera || _availableCameras.length < 2
                    ? null
                    : _toggleCamera,
                tooltip: 'Switch camera',
                icon: const Icon(Icons.cameraswitch_rounded),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: IconButton.filledTonal(
                onPressed:
                    (_latestPredictions.isEmpty && _detectedGesture == '--')
                    ? null
                    : _clearPredictions,
                tooltip: 'Clear predictions',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: isCameraReady
              ? _buildCameraBody(context, controller!)
              : _buildStateBody(context),
        ),
      ),
    );
  }

  Widget _buildCameraBody(BuildContext context, CameraController controller) {
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      key: const ValueKey<String>('camera-body'),
      builder: (context, constraints) {
        final isWideLayout = constraints.maxWidth >= 920;
        final horizontalPadding = isWideLayout ? 24.0 : 16.0;
        final maxPanelWidth = constraints.maxWidth - (horizontalPadding * 2);
        final heroPanelWidth = isWideLayout
            ? math.min(maxPanelWidth * 0.58, 560.0).toDouble()
            : maxPanelWidth;
        final sidePanelWidth = isWideLayout
            ? math.min(maxPanelWidth * 0.34, 360.0).toDouble()
            : maxPanelWidth;

        return Stack(
          fit: StackFit.expand,
          children: [
            _buildCameraPreview(controller),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withOpacity(0.34),
                        Colors.transparent,
                        Colors.black.withOpacity(0.78),
                      ],
                      stops: const [0.0, 0.38, 1.0],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  12,
                  horizontalPadding,
                  isWideLayout ? 24 : 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeaderChips(),
                    const Spacer(),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: isWideLayout
                          ? Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 16,
                              runSpacing: 16,
                              children: [
                                SizedBox(
                                  width: heroPanelWidth,
                                  child: _buildHeroPanel(context),
                                ),
                                SizedBox(
                                  width: sidePanelWidth,
                                  child: _buildPredictionsPanel(context),
                                ),
                              ],
                            )
                          : SizedBox(
                              width: maxPanelWidth,
                              child: _buildCompactBottomPanel(context),
                            ),
                    ),
                  ],
                ),
              ),
            ),
            if (_isSwitchingCamera)
              _buildBusyOverlay(
                context,
                accentColor: colorScheme.primary,
                label: 'Switching camera...',
              ),
          ],
        );
      },
    );
  }

  Widget _buildHeaderChips() {
    final modeColor = _isPredictionLocked
        ? const Color(0xFFFFD870)
        : const Color(0xFF8AF1C5);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _StatusChip(
            icon: Icons.camera_front_rounded,
            label: _cameraLabel,
            accentColor: const Color(0xFF9AD7FF),
          ),
          const SizedBox(width: 10),
          _StatusChip(
            icon: Icons.hd_rounded,
            label: _previewQualityLabel,
            accentColor: const Color(0xFF8AF1C5),
          ),
          const SizedBox(width: 10),
          _StatusChip(
            icon: _isLowLight
                ? Icons.wb_incandescent_rounded
                : Icons.light_mode_rounded,
            label: _lightingLabel,
            accentColor: _isLowLight
                ? const Color(0xFFFFD870)
                : const Color(0xFF8AF1C5),
          ),
          const SizedBox(width: 10),
          _StatusChip(
            icon: Icons.timer_outlined,
            label: _latencyLabel,
            accentColor: const Color(0xFF9AD7FF),
          ),
          const SizedBox(width: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _StatusChip(
              key: ValueKey<String>(_modeLabel),
              icon: _isPredictionLocked
                  ? Icons.lock_rounded
                  : Icons.bolt_rounded,
              label: _modeLabel,
              accentColor: modeColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactBottomPanel(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final predictions = _parsedPredictionEntries();
    final visiblePredictions = predictions
        .where((prediction) => prediction.displayLabel != 'NOTHING')
        .take(2)
        .toList(growable: false);
    final primaryPrediction =
        _lockedPrediction ?? _bestGesturePrediction(predictions);
    final confidence = primaryPrediction?.confidence ?? 0.0;
    final candidateLabel = primaryPrediction?.displayLabel ?? 'WAITING';
    final highlightColor = _isPredictionLocked
        ? const Color(0xFFFFD870)
        : const Color(0xFF8AF1C5);

    return _GlassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sign_language_rounded, color: highlightColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Live Recognition',
                  style: textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _buildCompactTag(_modeLabel, highlightColor),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: SizedBox(
                  key: ValueKey<String>('compact-$_detectedGesture'),
                  width: 110,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _detectedGesture,
                      style: textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        height: 0.92,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _statusMessage,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withOpacity(0.82),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildCompactTag(
                          _formatConfidence(confidence),
                          highlightColor,
                        ),
                        _buildCompactTag(
                          candidateLabel,
                          const Color(0xFF9AD7FF),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (visiblePredictions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Top Predictions',
              style: textTheme.labelLarge?.copyWith(
                color: Colors.white70,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Column(
              children: [
                for (var index = 0; index < visiblePredictions.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == visiblePredictions.length - 1 ? 0 : 12,
                    ),
                    child: _PredictionBar(
                      prediction: visiblePredictions[index],
                      accentColor: index == 0
                          ? const Color(0xFF8AF1C5)
                          : const Color(0xFF9AD7FF),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeroPanel(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final predictions = _parsedPredictionEntries();
    final primaryPrediction =
        _lockedPrediction ?? _bestGesturePrediction(predictions);
    final confidence = primaryPrediction?.confidence ?? 0.0;
    final candidateLabel = primaryPrediction?.displayLabel ?? 'WAITING';
    final highlightColor = _isPredictionLocked
        ? const Color(0xFFFFD870)
        : const Color(0xFF8AF1C5);

    return _GlassPanel(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: highlightColor.withOpacity(0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.sign_language_rounded, color: highlightColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Live Recognition',
                      style: textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Text(
                        _statusMessage,
                        key: ValueKey<String>(_statusMessage),
                        style: textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withOpacity(0.82),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const Text(
            'Detected Gesture',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            transitionBuilder: (child, animation) {
              final curvedAnimation = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              );
              return FadeTransition(
                opacity: curvedAnimation,
                child: ScaleTransition(
                  scale: Tween<double>(
                    begin: 0.94,
                    end: 1.0,
                  ).animate(curvedAnimation),
                  child: child,
                ),
              );
            },
            child: SizedBox(
              key: ValueKey<String>(_detectedGesture),
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _detectedGesture,
                  style: textTheme.displayLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    height: 0.94,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _buildMetricChip(
                icon: Icons.auto_graph_rounded,
                label: 'Confidence',
                value: _formatConfidence(confidence),
                accentColor: highlightColor,
              ),
              _buildMetricChip(
                icon: Icons.track_changes_rounded,
                label: 'Candidate',
                value: candidateLabel,
                accentColor: const Color(0xFF9AD7FF),
              ),
              _buildMetricChip(
                icon: _isPredictionLocked
                    ? Icons.lock_rounded
                    : Icons.bolt_rounded,
                label: 'Mode',
                value: _modeLabel,
                accentColor: _isPredictionLocked
                    ? const Color(0xFFFFD870)
                    : const Color(0xFF8AF1C5),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            'Recognition Confidence',
            style: textTheme.labelLarge?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: 0,
              end: confidence.clamp(0.0, 1.0).toDouble(),
            ),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 12,
                  backgroundColor: Colors.white.withOpacity(0.12),
                  valueColor: AlwaysStoppedAnimation<Color>(highlightColor),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            primaryPrediction == null
                ? _isLowLight
                      ? 'Lighting is low right now. A brighter view will improve detection.'
                      : 'Keep your hand centered, well lit, and within the frame.'
                : _isPredictionLocked
                ? 'High-confidence output is temporarily frozen to reduce flicker.'
                : _isLowLight
                ? 'Hold the gesture steady and add more light for better stability.'
                : 'Hold the gesture still for a moment to let it stabilize.',
            style: textTheme.bodySmall?.copyWith(
              color: Colors.white.withOpacity(0.78),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPredictionsPanel(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final predictions = _parsedPredictionEntries();
    final visiblePredictions = predictions
        .where((prediction) => prediction.displayLabel != 'NOTHING')
        .toList(growable: false);

    return _GlassPanel(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Top Predictions',
            style: textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Live model scores rendered as confidence bars for faster scanning.',
            style: textTheme.bodySmall?.copyWith(
              color: Colors.white.withOpacity(0.78),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          if (visiblePredictions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Text(
                'Waiting for a confident gesture...',
                style: textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withOpacity(0.78),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var index = 0; index < visiblePredictions.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == visiblePredictions.length - 1 ? 0 : 18,
                    ),
                    child: _PredictionBar(
                      prediction: visiblePredictions[index],
                      accentColor: index == 0
                          ? const Color(0xFF8AF1C5)
                          : index == 1
                          ? const Color(0xFF9AD7FF)
                          : const Color(0xFFFFD870),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildMetricChip({
    required IconData icon,
    required String label,
    required String value,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: accentColor),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactTag(String value, Color accentColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accentColor.withOpacity(0.28)),
      ),
      child: Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildStateBody(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final effectivePhase = _isSwitchingCamera
        ? _AiKamScreenPhase.initializing
        : _screenPhase;

    IconData icon;
    String title;
    String primaryButtonLabel;
    Future<void> Function()? primaryAction;

    switch (effectivePhase) {
      case _AiKamScreenPhase.initializing:
        icon = Icons.wifi_tethering_rounded;
        title = 'Preparing AI Camera';
        primaryButtonLabel = 'Initializing';
        primaryAction = null;
        break;
      case _AiKamScreenPhase.permissionRequired:
        icon = Icons.no_photography_outlined;
        title = 'Camera Access Needed';
        primaryButtonLabel = _isPermissionPermanentlyDenied
            ? 'Open Settings'
            : 'Allow Camera';
        primaryAction = _isPermissionPermanentlyDenied
            ? _openSystemSettings
            : _retryInitialization;
        break;
      case _AiKamScreenPhase.error:
        icon = Icons.error_outline_rounded;
        title = 'Unable to Start';
        primaryButtonLabel = 'Retry';
        primaryAction = _retryInitialization;
        break;
      case _AiKamScreenPhase.ready:
        icon = Icons.camera_alt_outlined;
        title = 'Camera Ready';
        primaryButtonLabel = 'Retry';
        primaryAction = _retryInitialization;
        break;
    }

    return Container(
      key: ValueKey<_AiKamScreenPhase>(effectivePhase),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colorScheme.surface,
            colorScheme.surfaceContainerHighest.withOpacity(0.45),
            colorScheme.surface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: _GlassPanel(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 32, color: colorScheme.primary),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _statusMessage,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (effectivePhase == _AiKamScreenPhase.initializing) ...[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 20),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed:
                              effectivePhase == _AiKamScreenPhase.initializing
                              ? null
                              : () async {
                                  await primaryAction?.call();
                                },
                          icon: Icon(
                            effectivePhase ==
                                    _AiKamScreenPhase.permissionRequired
                                ? Icons.camera_alt_rounded
                                : Icons.refresh_rounded,
                          ),
                          label: Text(primaryButtonLabel),
                        ),
                        if (effectivePhase !=
                            _AiKamScreenPhase.initializing) ...[
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).maybePop();
                            },
                            icon: const Icon(Icons.arrow_back_rounded),
                            label: const Text('Back'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBusyOverlay(
    BuildContext context, {
    required Color accentColor,
    required String label,
  }) {
    return Positioned.fill(
      child: IgnorePointer(
        child: ColoredBox(
          color: Colors.black.withOpacity(0.24),
          child: Center(
            child: _GlassPanel(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraPreview(CameraController controller) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return CameraPreview(controller);
    }

    final screenSize = MediaQuery.sizeOf(context);
    final isPortrait = screenSize.height >= screenSize.width;
    final previewWidth = isPortrait ? previewSize.height : previewSize.width;
    final previewHeight = isPortrait ? previewSize.width : previewSize.height;

    // Scale and crop the preview instead of stretching it so the feed stays
    // sharp across phones and larger tablet-sized layouts.
    return ColoredBox(
      color: Colors.black,
      child: ClipRect(
        child: SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: previewWidth,
              height: previewHeight,
              child: CameraPreview(controller),
            ),
          ),
        ),
      ),
    );
  }

  List<_PredictionEntry> _parsedPredictionEntries() {
    return _latestPredictions;
  }

  String _formatConfidence(double confidence) {
    if (confidence <= 0) {
      return '--';
    }

    return '${(confidence * 100).toStringAsFixed(0)}%';
  }
}
