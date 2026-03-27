import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class _PredictionEntry {
  const _PredictionEntry({
    required this.label,
    required this.confidence,
  });

  final String label;
  final double confidence;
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
  static const int _numResults = 3;
  static const int _stableWindowSize = 4;
  static const int _requiredStableMatches = 3;
  static const ResolutionPreset _cameraResolution = ResolutionPreset.low;
  static const Duration _minimumInferenceInterval = Duration(
    milliseconds: 220,
  );

  final List<_PredictionEntry> _recentLetterPredictions =
      <_PredictionEntry>[];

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
  CameraLensDirection _preferredLensDirection = CameraLensDirection.front;

  Float32List? _floatInputBuffer;
  Uint8List? _uint8InputBuffer;
  Float32List? _floatOutputBuffer;
  Uint8List? _uint8OutputBuffer;

  bool _isInterpreterReady = false;
  bool _isPredicting = false;
  DateTime? _lastInferenceStartedAt;

  String _statusMessage = 'Initializing hand sign detector...';
  String _detectedGesture = '--';
  String _predictionSummary = '';
  final bool _mirrorFrontCameraInput = true;

  String get _cameraLabel =>
      _preferredLensDirection == CameraLensDirection.front
      ? 'Front Camera'
      : 'Back Camera';

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final hasPermission = await _requestCameraPermission();
      if (!hasPermission) {
        _setStatus('Camera permission is required to detect hand signs.');
        return;
      }

      await _loadModelAndLabels();
      await _initializeCamera();
      _setStatus('Point a hand sign at the camera.');
    } catch (e, stackTrace) {
      debugPrint('AI Kam initialization error: $e\n$stackTrace');
      _setStatus('Failed to initialize hand sign detection.');
    }
  }

  Future<bool> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    return status.isGranted;
  }

  Future<void> _loadModelAndLabels() async {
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
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw StateError('No camera found on this device.');
    }

    _availableCameras = cameras;
    await _startCamera(_preferredLensDirection);
  }

  Future<void> _startCamera(CameraLensDirection lensDirection) async {
    final selectedCamera = _availableCameras.firstWhere(
      (camera) => camera.lensDirection == lensDirection,
      orElse: () => _availableCameras.first,
    );

    final previousController = _cameraController;
    if (previousController != null) {
      if (previousController.value.isStreamingImages) {
        await previousController.stopImageStream().catchError((Object _) {});
      }
      await previousController.dispose();
    }

    final controller = CameraController(
      selectedCamera,
      _cameraResolution,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    await controller.initialize();

    _cameraController = controller;
    _preferredLensDirection = selectedCamera.lensDirection;
    _recentLetterPredictions.clear();

    if (mounted) {
      setState(() {});
    }

    await controller.startImageStream(_processCameraImage);
  }

  Future<void> _toggleCamera() async {
    if (_availableCameras.length < 2) {
      _setStatus('Only one camera is available on this device.');
      return;
    }

    final nextLensDirection =
        _preferredLensDirection == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;

    try {
      _setStatus('Switching camera...');
      await _startCamera(nextLensDirection);
      _setStatus('Using ${_cameraLabel.toLowerCase()}.');
    } catch (e, stackTrace) {
      debugPrint('Camera switch error: $e\n$stackTrace');
      _setStatus('Unable to switch camera.');
    }
  }

  void _processCameraImage(CameraImage image) {
    if (!_isInterpreterReady || _isPredicting) {
      return;
    }

    final now = DateTime.now();
    final lastInferenceStartedAt = _lastInferenceStartedAt;
    if (lastInferenceStartedAt != null &&
        now.difference(lastInferenceStartedAt) < _minimumInferenceInterval) {
      return;
    }

    _lastInferenceStartedAt = now;
    unawaited(_runInferenceOnFrame(image));
  }

  Future<void> _runInferenceOnFrame(CameraImage image) async {
    final interpreter = _interpreter;
    final controller = _cameraController;
    if (interpreter == null || controller == null || !_isInterpreterReady) {
      return;
    }

    _isPredicting = true;

    try {
      final preparedImage = _prepareImage(
        image: image,
        controller: controller,
      );
      final predictions = await _runModelOnPreparedImage(
        preparedImage: preparedImage,
      );
      final livePrediction = _bestLetterPrediction(predictions);
      final detectedGesture = _resolveStableGesture(livePrediction);
      final statusMessage = _buildStatusMessage(
        livePrediction: livePrediction,
        detectedGesture: detectedGesture,
      );

      if (!mounted) {
        return;
      }

      _updateUiState(
        detectedGesture: detectedGesture,
        predictionSummary: _formatPredictions(predictions),
        statusMessage: statusMessage,
      );
    } catch (e, stackTrace) {
      debugPrint('AI Kam inference error: $e\n$stackTrace');
      _setStatus('Unable to process camera frames for hand sign detection.');
    } finally {
      _isPredicting = false;
    }
  }

  img.Image _prepareImage({
    required CameraImage image,
    required CameraController controller,
  }) {
    final rgbImage = _convertCameraImageToRgb(image);
    final rotationDegrees = _getImageRotation(controller);
    final rotatedImage = rotationDegrees == 0
        ? rgbImage
        : img.copyRotate(rgbImage, angle: rotationDegrees);
    final normalizedImage =
        controller.description.lensDirection == CameraLensDirection.front &&
            _mirrorFrontCameraInput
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
        final gray = ((rgbBytes[sourceIndex] +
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

  _PredictionEntry? _bestLetterPrediction(List<_PredictionEntry> predictions) {
    for (final prediction in predictions) {
      if (prediction.label.toUpperCase() != 'NOTHING') {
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
      return livePrediction.label.toUpperCase();
    }

    return '--';
  }

  String _buildStatusMessage({
    required _PredictionEntry? livePrediction,
    required String detectedGesture,
  }) {
    if (detectedGesture != '--') {
      return 'Detected hand sign: $detectedGesture';
    }

    if (livePrediction == null ||
        livePrediction.confidence < _displayPredictionThreshold) {
      return 'No confident hand sign detected.';
    }

    return 'Hold ${livePrediction.label.toUpperCase()} steady...';
  }

  String _formatPredictions(List<_PredictionEntry> predictions) {
    if (predictions.isEmpty) {
      return 'No predictions yet.';
    }

    return predictions
        .map(
          (prediction) =>
              '${prediction.label.toUpperCase()} ${prediction.confidence.toStringAsFixed(3)}',
        )
        .join('\n');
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
        final green =
            (yValue - 0.344136 * uValue - 0.714136 * vValue).round().clamp(
                  0,
                  255,
                );
        final blue = (yValue + 1.772 * uValue).round().clamp(0, 255);

        rgbImage.setPixelRgb(x, y, red, green, blue);
      }
    }

    return rgbImage;
  }

  int _getImageRotation(CameraController controller) {
    final orientation =
        controller.value.previewPauseOrientation ??
        controller.value.lockedCaptureOrientation ??
        controller.value.deviceOrientation;

    int deviceRotation;
    switch (orientation) {
      case DeviceOrientation.portraitUp:
        deviceRotation = 0;
        break;
      case DeviceOrientation.landscapeLeft:
        deviceRotation = 90;
        break;
      case DeviceOrientation.portraitDown:
        deviceRotation = 180;
        break;
      case DeviceOrientation.landscapeRight:
        deviceRotation = 270;
        break;
    }

    final sensorOrientation = controller.description.sensorOrientation;
    if (controller.description.lensDirection == CameraLensDirection.front) {
      return (sensorOrientation + deviceRotation) % 360;
    }

    return (sensorOrientation - deviceRotation + 360) % 360;
  }

  String _cleanLabel(String rawLabel) {
    final trimmed = rawLabel.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    return trimmed.replaceFirst(RegExp(r'^\d+\s+'), '').trim();
  }

  void _setStatus(String message) {
    if (!mounted) {
      _statusMessage = message;
      return;
    }

    setState(() {
      _statusMessage = message;
    });
  }

  void _updateUiState({
    required String detectedGesture,
    required String predictionSummary,
    required String statusMessage,
  }) {
    if (!mounted) {
      _detectedGesture = detectedGesture;
      _predictionSummary = predictionSummary;
      _statusMessage = statusMessage;
      return;
    }

    if (_detectedGesture == detectedGesture &&
        _predictionSummary == predictionSummary &&
        _statusMessage == statusMessage) {
      return;
    }

    setState(() {
      _detectedGesture = detectedGesture;
      _predictionSummary = predictionSummary;
      _statusMessage = statusMessage;
    });
  }

  void _clearPredictions() {
    _recentLetterPredictions.clear();

    if (!mounted) {
      return;
    }

    setState(() {
      _detectedGesture = '--';
      _predictionSummary = '';
      _statusMessage =
          'Prediction view cleared. Point a hand sign at the camera.';
    });
  }

  @override
  void dispose() {
    final controller = _cameraController;
    if (controller != null) {
      if (controller.value.isStreamingImages) {
        unawaited(controller.stopImageStream().catchError((Object _) {}));
      }
      unawaited(controller.dispose());
    }

    unawaited(_isolateInterpreter?.close() ?? Future<void>.value());
    _interpreter?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;
    final isCameraReady = controller?.value.isInitialized == true;
    final isInitializing = _statusMessage == 'Initializing hand sign detector...';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('AI Kam'),
        actions: [
          IconButton(
            onPressed: _toggleCamera,
            icon: const Icon(Icons.cameraswitch),
            tooltip: 'Switch camera',
          ),
          IconButton(
            onPressed: _clearPredictions,
            icon: const Icon(Icons.clear),
            tooltip: 'Clear predictions',
          ),
        ],
      ),
      body: isCameraReady
          ? Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(controller!),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Align(
                          alignment: Alignment.topLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black87,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  _cameraLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black87,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Text(
                                  'Performance Tuned',
                                  style: TextStyle(
                                    color: Colors.greenAccent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _statusMessage,
                                style: const TextStyle(
                                  color: Colors.greenAccent,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Detected Gesture',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _detectedGesture,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 40,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Top Predictions',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _predictionSummary.isEmpty
                                    ? 'Waiting for camera frames...'
                                    : _predictionSummary,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isInitializing) ...[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 18),
                    ],
                    Text(
                      _statusMessage,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
