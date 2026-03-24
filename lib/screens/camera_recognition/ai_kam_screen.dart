import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hand_landmarker/hand_landmarker.dart';
import 'package:kamai/screens/camera_recognition/hand_sign_detector.dart';
import 'package:kamai/services/tflite_service.dart';

class _WeightedModelOutput {
  const _WeightedModelOutput({required this.output, required this.weight});

  final List<double> output;
  final double weight;
}

class _LandmarkCandidatePrediction {
  const _LandmarkCandidatePrediction({
    required this.candidateName,
    required this.weight,
    required this.output,
    required this.prediction,
    required this.margin,
  });

  final String candidateName;
  final double weight;
  final List<double> output;
  final PredictionResult prediction;
  final double margin;
}

class AIKamScreen extends StatefulWidget {
  const AIKamScreen({super.key});

  @override
  State<AIKamScreen> createState() => _AIKamScreenState();
}

class _AIKamScreenState extends State<AIKamScreen> {
  static const String _idlePrompt =
      'Perform a hand sign. J and Z are disabled for stability.';
  static const double _minimumPredictionConfidence = 0.72;
  static const int _predictionWindowSize = 3;
  static const int _minimumStableVotes = 2;
  static const double _minimumStableRatio = 0.67;
  static const double _minimumStableScore = 1.15;
  static const double _minimumScoreMargin = 0.10;
  static const double _minimumNonLetterConfidence = 0.6;
  static const double _nonLetterSuppressionMargin = 0.08;
  static const double _fastPathConfidence = 0.90;
  static const double _fastPathMargin = 0.18;
  static const int _requiredPoseChangeFrames = 2;
  static const int _requiredNoHandFramesToReset = 2;
  static const int _processEveryNthFrame = 1;
  static const Duration _minimumProcessingInterval = Duration(milliseconds: 75);
  static const bool _enforceDynamicMotion = false;
  static const int _dynamicMotionHistoryLength = 6;
  static const double _dynamicMotionThreshold = 0.08;
  static const String _dynamicSignMessage =
      'J and Z are disabled in this build to reduce false positives.';
  static const List<double> _rankWeights = <double>[1.0, 0.75, 0.55, 0.35, 0.2];
  static const List<double> _stabilityWeights = <double>[0.7, 0.95, 1.15];

  CameraController? controller;
  HandLandmarkerPlugin? handLandmarker;

  final tflite = TFLiteService();
  final detector = HandSignDetector();

  String prediction = 'Initializing hand sign detector...';
  String detectedLetter = '--';
  String recognizedText = '';
  bool isProcessing = false;
  int frameCount = 0;
  DateTime? _lastProcessingStartedAt;
  final List<PredictionResult> _recentPredictions = <PredictionResult>[];
  final List<List<Offset>> _recentLandmarkFrames = <List<Offset>>[];
  String? _lockedLetter;
  String? _pendingLetter;
  String? _preferredLandmarkCandidateName;
  int _pendingLetterFrames = 0;
  int _framesWithoutHand = 0;

  @override
  void initState() {
    super.initState();
    initAll();
  }

  Future<void> initAll() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      _updatePrediction(
        'Hand sign recognition is currently supported on Android only.',
      );
      return;
    }

    try {
      await tflite.loadModel();
      handLandmarker = _createHandLandmarker();
      await initCamera();
    } catch (e, stackTrace) {
      debugPrint('Initialization error: $e\n$stackTrace');
      _updatePrediction('Failed to initialize hand sign recognition.');
    }
  }

  HandLandmarkerPlugin _createHandLandmarker() {
    try {
      return HandLandmarkerPlugin.create(
        numHands: 1,
        minHandDetectionConfidence: 0.5,
        delegate: HandLandmarkerDelegate.gpu,
      );
    } catch (e) {
      debugPrint('GPU hand landmarker init failed, falling back to CPU: $e');
      return HandLandmarkerPlugin.create(
        numHands: 1,
        minHandDetectionConfidence: 0.5,
        delegate: HandLandmarkerDelegate.cpu,
      );
    }
  }

  Future<void> initCamera() async {
    final cameras = await availableCameras();
    final selectedCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    final cameraController = CameraController(
      selectedCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    await cameraController.initialize();
    await cameraController.setFocusMode(FocusMode.auto).catchError((_) {});
    await cameraController
        .setExposureMode(ExposureMode.auto)
        .catchError((_) {});
    controller = cameraController;
    await cameraController.startImageStream(_processCameraImage);

    if (mounted) {
      setState(() {});
    }
  }

  void _updatePrediction(String newPrediction) {
    if (!mounted || prediction == newPrediction) {
      return;
    }

    setState(() {
      prediction = newPrediction;
    });
  }

  void _setProcessing(bool value) {
    if (isProcessing == value) {
      return;
    }

    isProcessing = value;
  }

  void _setDetectedLetter(String value) {
    if (!mounted || detectedLetter == value) {
      return;
    }

    setState(() {
      detectedLetter = value;
    });
  }

  void _appendRecognizedLetter(String value) {
    if (!mounted) {
      recognizedText += value;
      return;
    }

    setState(() {
      recognizedText += value;
    });
  }

  void _clearResult() {
    _clearPredictionState();

    if (!mounted) {
      detectedLetter = '--';
      recognizedText = '';
      prediction = 'Result cleared. $_idlePrompt';
      return;
    }

    setState(() {
      detectedLetter = '--';
      recognizedText = '';
      prediction = 'Result cleared. $_idlePrompt';
    });
  }

  void _clearPredictionState() {
    _recentPredictions.clear();
    _recentLandmarkFrames.clear();
    _lockedLetter = null;
    _pendingLetter = null;
    _preferredLandmarkCandidateName = null;
    _pendingLetterFrames = 0;
    _framesWithoutHand = 0;
  }

  void _clearPredictionWindow() {
    _recentPredictions.clear();
  }

  void _resetPendingLetter() {
    _pendingLetter = null;
    _pendingLetterFrames = 0;
  }

  void _resetRecognitionSession({bool resetLock = false}) {
    _clearPredictionWindow();
    _resetPendingLetter();
    _recentLandmarkFrames.clear();
    if (resetLock) {
      _lockedLetter = null;
    }
  }

  void _handlePrediction(PredictionResult result) {
    _framesWithoutHand = 0;

    if (_enforceDynamicMotion &&
        _isDynamicLetter(result.label) &&
        !_hasRequiredDynamicMotion(result.label)) {
      _clearPredictionWindow();
      _resetPendingLetter();
      _setDetectedLetter('--');
      _updatePrediction(_dynamicSignMessage);
      return;
    }

    final liveLabel = result.isTargetLetter ? result.label.toUpperCase() : '--';
    _setDetectedLetter(liveLabel);

    if (!result.isTargetLetter ||
        result.confidence < _minimumPredictionConfidence) {
      _clearPredictionWindow();
      _resetPendingLetter();
      _updatePrediction(
        result.isTargetLetter ? 'Hold $liveLabel steady' : 'No confident match',
      );
      return;
    }

    _recentPredictions.add(result);
    if (_recentPredictions.length > _predictionWindowSize) {
      _recentPredictions.removeAt(0);
    }

    final stableResult = _getStablePrediction();
    if (stableResult == null) {
      _updatePrediction('Stabilizing $liveLabel...');
      return;
    }

    final label = stableResult.label.toUpperCase();
    _setDetectedLetter(label);

    if (_lockedLetter == null) {
      _commitLetter(label, stableResult.confidence);
      return;
    }

    if (_lockedLetter == label) {
      _resetPendingLetter();
      _updatePrediction('Detected letter: $label');
      return;
    }

    if (_pendingLetter == label) {
      _pendingLetterFrames++;
    } else {
      _pendingLetter = label;
      _pendingLetterFrames = 1;
    }

    if (_pendingLetterFrames < _requiredPoseChangeFrames) {
      _updatePrediction('New letter $label detected. Hold to confirm.');
      return;
    }

    _commitLetter(label, stableResult.confidence);
  }

  void _commitLetter(String label, double confidence) {
    _setDetectedLetter(label);
    _appendRecognizedLetter(label);
    _lockedLetter = label;
    _clearPredictionWindow();
    _resetPendingLetter();
    _updatePrediction(
      'Added letter: $label (${(confidence * 100).toStringAsFixed(1)}%)',
    );
  }

  PredictionResult? _getStablePrediction() {
    if (_recentPredictions.length < _minimumStableVotes) {
      return null;
    }

    final counts = <String, int>{};
    final confidenceTotals = <String, double>{};
    final weightedScores = <String, double>{};
    final weightedConfidenceTotals = <String, double>{};
    final totalWeights = <String, double>{};
    final bestResults = <String, PredictionResult>{};
    final weightOffset = _stabilityWeights.length - _recentPredictions.length;

    for (var index = 0; index < _recentPredictions.length; index++) {
      final result = _recentPredictions[index];
      final label = result.label.toUpperCase();
      final weight = _stabilityWeights[weightOffset + index];

      counts[label] = (counts[label] ?? 0) + 1;
      confidenceTotals[label] =
          (confidenceTotals[label] ?? 0.0) + result.confidence;
      weightedScores[label] =
          (weightedScores[label] ?? 0.0) + (result.confidence * weight);
      weightedConfidenceTotals[label] =
          (weightedConfidenceTotals[label] ?? 0.0) +
          (result.confidence * weight);
      totalWeights[label] = (totalWeights[label] ?? 0.0) + weight;

      final bestResult = bestResults[label];
      if (bestResult == null || result.confidence > bestResult.confidence) {
        bestResults[label] = result;
      }
    }

    String? dominantLabel;
    var dominantVotes = 0;
    var dominantAverageConfidence = 0.0;
    var dominantScore = 0.0;
    var runnerUpScore = 0.0;

    for (final entry in weightedScores.entries) {
      final label = entry.key;
      final score = entry.value;
      final votes = counts[label] ?? 0;
      final averageConfidence =
          (weightedConfidenceTotals[label] ?? 0.0) /
          (totalWeights[label] ?? 1.0);

      if (dominantLabel == null ||
          score > dominantScore ||
          (score == dominantScore &&
              averageConfidence > dominantAverageConfidence)) {
        runnerUpScore = dominantScore;
        dominantLabel = label;
        dominantVotes = votes;
        dominantAverageConfidence = averageConfidence;
        dominantScore = score;
      } else if (score > runnerUpScore) {
        runnerUpScore = score;
      }
    }

    if (dominantLabel == null) {
      return null;
    }

    final stableRatio = dominantVotes / _recentPredictions.length;
    if (dominantVotes < _minimumStableVotes ||
        stableRatio < _minimumStableRatio ||
        dominantScore < _minimumStableScore ||
        (dominantScore - runnerUpScore) < _minimumScoreMargin) {
      return null;
    }

    final representative = bestResults[dominantLabel]!;
    return PredictionResult(
      index: representative.index,
      label: dominantLabel,
      confidence: dominantAverageConfidence,
      isTargetLetter: representative.isTargetLetter,
    );
  }

  bool _isDynamicLetter(String label) {
    final normalized = label.toUpperCase();
    return normalized == 'J' || normalized == 'Z';
  }

  void _recordLandmarkFrame(List<Offset> landmarks) {
    _recentLandmarkFrames.add(List<Offset>.from(landmarks, growable: false));
    if (_recentLandmarkFrames.length > _dynamicMotionHistoryLength) {
      _recentLandmarkFrames.removeAt(0);
    }
  }

  double _calculateRelativeTipMotion(int landmarkIndex) {
    if (_recentLandmarkFrames.length < 2) {
      return 0.0;
    }

    final relativePoints = _recentLandmarkFrames
        .map((frame) {
          final wrist = frame.first;
          return frame[landmarkIndex] - wrist;
        })
        .toList(growable: false);

    var minX = relativePoints.first.dx;
    var maxX = relativePoints.first.dx;
    var minY = relativePoints.first.dy;
    var maxY = relativePoints.first.dy;
    var pathLength = 0.0;

    for (var i = 1; i < relativePoints.length; i++) {
      final current = relativePoints[i];
      final previous = relativePoints[i - 1];
      final delta = current - previous;
      pathLength += delta.distance;

      if (current.dx < minX) {
        minX = current.dx;
      }
      if (current.dx > maxX) {
        maxX = current.dx;
      }
      if (current.dy < minY) {
        minY = current.dy;
      }
      if (current.dy > maxY) {
        maxY = current.dy;
      }
    }

    final horizontalSpan = maxX - minX;
    final verticalSpan = maxY - minY;
    final span = horizontalSpan > verticalSpan ? horizontalSpan : verticalSpan;
    return pathLength > span ? pathLength : span;
  }

  bool _hasRequiredDynamicMotion(String label) {
    if (!_enforceDynamicMotion) {
      return true;
    }

    switch (label.toUpperCase()) {
      case 'J':
        return _calculateRelativeTipMotion(20) >= _dynamicMotionThreshold;
      case 'Z':
        return _calculateRelativeTipMotion(8) >= _dynamicMotionThreshold;
      default:
        return true;
    }
  }

  PredictionResult? _buildConsensusPrediction({
    required Map<String, double> scoreTotals,
    required Map<String, double> confidenceTotals,
    required Map<String, int> supportCounts,
    required Map<String, PredictionResult> bestResults,
  }) {
    String? selectedLabel;
    var selectedScore = 0.0;
    var selectedAverageConfidence = 0.0;
    var selectedSupport = 0;

    for (final entry in scoreTotals.entries) {
      final label = entry.key;
      final score = entry.value;
      final support = supportCounts[label] ?? 0;
      if (support == 0) {
        continue;
      }

      final averageConfidence = (confidenceTotals[label] ?? 0.0) / support;
      if (selectedLabel == null ||
          score > selectedScore ||
          (score == selectedScore &&
              averageConfidence > selectedAverageConfidence) ||
          (score == selectedScore &&
              averageConfidence == selectedAverageConfidence &&
              support > selectedSupport)) {
        selectedLabel = label;
        selectedScore = score;
        selectedAverageConfidence = averageConfidence;
        selectedSupport = support;
      }
    }

    if (selectedLabel == null) {
      return null;
    }

    final representative = bestResults[selectedLabel]!;
    return PredictionResult(
      index: representative.index,
      label: selectedLabel,
      confidence: selectedAverageConfidence,
      isTargetLetter: representative.isTargetLetter,
    );
  }

  PredictionResult? _tryFastPrediction(List<double> output) {
    final topOverall = tflite.getTopPrediction(output, lettersOnly: false);
    if (topOverall == null || !topOverall.isTargetLetter) {
      return null;
    }

    final rankedLetters = tflite.getRankedPredictions(
      output,
      topK: 2,
      lettersOnly: true,
    );
    if (rankedLetters.isEmpty) {
      return null;
    }

    final topLetter = rankedLetters.first;
    final runnerUpConfidence = rankedLetters.length > 1
        ? rankedLetters[1].confidence
        : 0.0;
    final margin = topLetter.confidence - runnerUpConfidence;

    if (topLetter.confidence < _fastPathConfidence ||
        margin < _fastPathMargin) {
      return null;
    }

    return topLetter;
  }

  double _predictionMargin(List<double> output) {
    final ranked = tflite.getRankedPredictions(output, topK: 2);
    if (ranked.isEmpty) {
      return 0.0;
    }

    final runnerUpConfidence = ranked.length > 1 ? ranked[1].confidence : 0.0;
    return ranked.first.confidence - runnerUpConfidence;
  }

  List<HandFeatureCandidate> _prioritizeLandmarkCandidates(
    List<HandFeatureCandidate> candidates,
  ) {
    final preferredName = _preferredLandmarkCandidateName;
    if (preferredName == null) {
      return candidates;
    }

    final prioritized = List<HandFeatureCandidate>.from(candidates);
    prioritized.sort((left, right) {
      if (left.name == preferredName) {
        return -1;
      }
      if (right.name == preferredName) {
        return 1;
      }
      return 0;
    });
    return List<HandFeatureCandidate>.unmodifiable(prioritized);
  }

  _LandmarkCandidatePrediction _evaluateLandmarkCandidate(
    HandFeatureCandidate candidate,
  ) {
    final output = tflite.runModel(candidate.vector);
    final prediction = tflite.getPredictionResult(output);
    final margin = _predictionMargin(output);

    return _LandmarkCandidatePrediction(
      candidateName: candidate.name,
      weight: candidate.weight,
      output: output,
      prediction: prediction,
      margin: margin,
    );
  }

  double _landmarkCandidateScore(_LandmarkCandidatePrediction candidate) {
    var score = candidate.prediction.confidence + (candidate.margin * 0.85);
    score += candidate.weight * 0.05;
    if (candidate.candidateName == _preferredLandmarkCandidateName) {
      score += 0.04;
    }
    return score;
  }

  PredictionResult _resolveCandidatePrediction(
    List<_WeightedModelOutput> candidateOutputs,
  ) {
    if (candidateOutputs.isEmpty) {
      return const PredictionResult(
        index: -1,
        label: 'Unknown',
        confidence: 0.0,
        isTargetLetter: false,
      );
    }

    final primaryOutput = candidateOutputs.first.output;
    final fastPrediction = _tryFastPrediction(primaryOutput);
    if (fastPrediction != null) {
      return fastPrediction;
    }

    final scoreTotals = <String, double>{};
    final supportCounts = <String, int>{};
    final confidenceTotals = <String, double>{};
    final bestResults = <String, PredictionResult>{};
    var suppressedCandidateCount = 0;

    for (final candidateOutput in candidateOutputs) {
      final output = candidateOutput.output;
      final topOverall = tflite.getTopPrediction(output, lettersOnly: false);
      final rankedCandidates = tflite.getRankedPredictions(
        output,
        topK: _rankWeights.length,
      );
      final bestLetter = rankedCandidates.isEmpty
          ? null
          : rankedCandidates.first;

      final shouldSuppressLetterVote =
          topOverall != null &&
          !topOverall.isTargetLetter &&
          topOverall.confidence >= _minimumNonLetterConfidence &&
          (bestLetter == null ||
              topOverall.confidence >=
                  (bestLetter.confidence + _nonLetterSuppressionMargin));

      if (shouldSuppressLetterVote) {
        suppressedCandidateCount++;
        continue;
      }

      for (var rank = 0; rank < rankedCandidates.length; rank++) {
        final candidate = rankedCandidates[rank];
        final label = candidate.label.toUpperCase();
        final rankWeight = rank < _rankWeights.length
            ? _rankWeights[rank]
            : _rankWeights.last;
        final weight = rankWeight * candidateOutput.weight;

        scoreTotals[label] =
            (scoreTotals[label] ?? 0.0) + (candidate.confidence * weight);
        supportCounts[label] = (supportCounts[label] ?? 0) + 1;
        confidenceTotals[label] =
            (confidenceTotals[label] ?? 0.0) + candidate.confidence;

        final bestResult = bestResults[label];
        if (bestResult == null ||
            candidate.confidence > bestResult.confidence) {
          bestResults[label] = candidate;
        }
      }
    }

    final bestOverall = _buildConsensusPrediction(
      scoreTotals: scoreTotals,
      confidenceTotals: confidenceTotals,
      supportCounts: supportCounts,
      bestResults: bestResults,
    );

    if (bestOverall == null) {
      return const PredictionResult(
        index: -1,
        label: 'Unknown',
        confidence: 0.0,
        isTargetLetter: false,
      );
    }

    if (suppressedCandidateCount >= candidateOutputs.length) {
      return const PredictionResult(
        index: -1,
        label: 'Unknown',
        confidence: 0.0,
        isTargetLetter: false,
      );
    }

    return bestOverall;
  }

  PredictionResult _runBestImagePrediction({
    required CameraImage image,
    required List<Landmark> handLandmarks,
    required int rotationDegrees,
    required int inputWidth,
    required int inputHeight,
  }) {
    final candidateInputs = detector.buildImageCandidates(
      cameraImage: image,
      landmarks: handLandmarks,
      rotationDegrees: rotationDegrees,
      inputWidth: inputWidth,
      inputHeight: inputHeight,
    );
    final candidateOutputs = <_WeightedModelOutput>[
      _WeightedModelOutput(
        output: tflite.runImageModel(candidateInputs.first.tensor),
        weight: candidateInputs.first.weight,
      ),
    ];

    for (var index = 1; index < candidateInputs.length; index++) {
      final candidate = candidateInputs[index];
      candidateOutputs.add(
        _WeightedModelOutput(
          output: tflite.runImageModel(candidate.tensor),
          weight: candidate.weight,
        ),
      );
    }

    return _resolveCandidatePrediction(candidateOutputs);
  }

  PredictionResult _runBestLandmarkPrediction({
    required List<Landmark> handLandmarks,
    required int expectedInputLength,
  }) {
    final candidateInputs = _prioritizeLandmarkCandidates(
      detector.buildLandmarkCandidates(
        landmarks: handLandmarks,
        expectedInputLength: expectedInputLength,
      ),
    );

    _LandmarkCandidatePrediction? bestCandidate;
    var bestScore = double.negativeInfinity;

    for (var index = 0; index < candidateInputs.length; index++) {
      final candidate = _evaluateLandmarkCandidate(candidateInputs[index]);
      if (!candidate.prediction.isTargetLetter) {
        continue;
      }

      final score = _landmarkCandidateScore(candidate);
      if (score > bestScore) {
        bestScore = score;
        bestCandidate = candidate;
      }

      if (index == 0 &&
          candidate.prediction.confidence >= _fastPathConfidence &&
          candidate.margin >= _fastPathMargin) {
        _preferredLandmarkCandidateName = candidate.candidateName;
        return candidate.prediction;
      }
    }

    if (bestCandidate == null) {
      return const PredictionResult(
        index: -1,
        label: 'Unknown',
        confidence: 0.0,
        isTargetLetter: false,
      );
    }

    if (bestCandidate.prediction.confidence >= _minimumPredictionConfidence) {
      _preferredLandmarkCandidateName = bestCandidate.candidateName;
    }

    return bestCandidate.prediction;
  }

  PredictionResult _runBestPrediction({
    required CameraImage image,
    required List<Hand> hands,
    required int rotationDegrees,
  }) {
    final handLandmarks = hands.first.landmarks;

    if (tflite.expectsImageInput) {
      final inputWidth = tflite.inputWidth;
      final inputHeight = tflite.inputHeight;
      final inputChannels = tflite.inputChannels;
      if (inputWidth == null || inputHeight == null || inputChannels != 3) {
        throw UnsupportedError(
          'Expected an RGB image model, got input shape ${tflite.inputShape}.',
        );
      }

      return _runBestImagePrediction(
        image: image,
        handLandmarks: handLandmarks,
        rotationDegrees: rotationDegrees,
        inputWidth: inputWidth,
        inputHeight: inputHeight,
      );
    }

    final expectedInputLength = tflite.expectedInputLength;
    if (expectedInputLength == null) {
      throw UnsupportedError(
        'Unable to read model input shape ${tflite.inputShape}.',
      );
    }

    return _runBestLandmarkPrediction(
      handLandmarks: handLandmarks,
      expectedInputLength: expectedInputLength,
    );
  }

  void _handleNoHandDetected() {
    _recentLandmarkFrames.clear();
    _clearPredictionWindow();
    _resetPendingLetter();
    _framesWithoutHand++;

    if (_framesWithoutHand >= _requiredNoHandFramesToReset) {
      _lockedLetter = null;
      _setDetectedLetter('--');
    }

    _updatePrediction('No hand detected');
  }

  List<Hand> _detectHands(
    CameraImage image,
    int rotationDegrees,
    HandLandmarkerPlugin landmarker,
  ) {
    return landmarker.detect(image, rotationDegrees);
  }

  int _getImageRotation(CameraController cameraController) {
    final orientation =
        cameraController.value.previewPauseOrientation ??
        cameraController.value.lockedCaptureOrientation ??
        cameraController.value.deviceOrientation;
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

    final sensorOrientation = cameraController.description.sensorOrientation;
    if (cameraController.description.lensDirection ==
        CameraLensDirection.front) {
      return (sensorOrientation + deviceRotation) % 360;
    }

    return (sensorOrientation - deviceRotation + 360) % 360;
  }

  Size _getPreviewLayoutSize(CameraController cameraController) {
    final previewSize = cameraController.value.previewSize;
    if (previewSize == null) {
      return const Size(1, 1);
    }

    final orientation =
        cameraController.value.previewPauseOrientation ??
        cameraController.value.lockedCaptureOrientation ??
        cameraController.value.deviceOrientation;
    final isLandscape =
        orientation == DeviceOrientation.landscapeLeft ||
        orientation == DeviceOrientation.landscapeRight;

    return isLandscape
        ? Size(previewSize.width, previewSize.height)
        : Size(previewSize.height, previewSize.width);
  }

  void _processCameraImage(CameraImage image) {
    final cameraController = controller;
    final landmarker = handLandmarker;

    if (cameraController == null ||
        !cameraController.value.isInitialized ||
        landmarker == null) {
      return;
    }

    frameCount++;
    final now = DateTime.now();
    final lastProcessingStartedAt = _lastProcessingStartedAt;
    if (frameCount % _processEveryNthFrame != 0 ||
        isProcessing ||
        (lastProcessingStartedAt != null &&
            now.difference(lastProcessingStartedAt) <
                _minimumProcessingInterval)) {
      return;
    }

    _lastProcessingStartedAt = now;
    _setProcessing(true);
    final rotationDegrees = _getImageRotation(cameraController);

    List<Hand> hands;
    try {
      hands = _detectHands(image, rotationDegrees, landmarker);
    } catch (e, stackTrace) {
      debugPrint('Hand detection error: $e\n$stackTrace');
      _resetRecognitionSession();
      _updatePrediction('Hand detector error: ${e.toString()}');
      _setProcessing(false);
      return;
    }

    try {
      if (hands.isEmpty) {
        _handleNoHandDetected();
        return;
      }

      final handLandmarks = hands.first.landmarks;
      final landmarks = handLandmarks
          .map((landmark) => Offset(landmark.x, landmark.y))
          .toList(growable: false);

      if (handLandmarks.length != HandSignDetector.expectedLandmarkCount) {
        _resetRecognitionSession();
        _updatePrediction('Invalid hand data');
        return;
      }

      _recordLandmarkFrame(landmarks);
      final result = _runBestPrediction(
        image: image,
        hands: hands,
        rotationDegrees: rotationDegrees,
      );
      _handlePrediction(result);
    } catch (e, stackTrace) {
      debugPrint('Classification error: $e\n$stackTrace');
      _resetRecognitionSession();
      _updatePrediction('Classification error: ${e.toString()}');
    } finally {
      _setProcessing(false);
    }
  }

  @override
  void dispose() {
    final cameraController = controller;
    if (cameraController != null) {
      if (cameraController.value.isStreamingImages) {
        unawaited(cameraController.stopImageStream().catchError((Object _) {}));
      }
      unawaited(cameraController.dispose());
    }

    handLandmarker?.dispose();
    tflite.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cameraController = controller;
    final isLive = cameraController?.value.isInitialized == true;

    if (defaultTargetPlatform != TargetPlatform.android) {
      return Scaffold(
        appBar: AppBar(title: const Text('AI Kam')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              prediction,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ),
      );
    }

    if (cameraController == null || !cameraController.value.isInitialized) {
      final isStarting = prediction == 'Initializing hand sign detector...';
      return Scaffold(
        appBar: AppBar(title: const Text('AI Kam')),
        body: Center(
          child: isStarting
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    prediction,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
        ),
      );
    }

    final previewLayout = _getPreviewLayoutSize(cameraController);
    final previewWidth = previewLayout.width;
    final previewHeight = previewLayout.height;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                alignment: Alignment.center,
                child: SizedBox(
                  width: previewWidth,
                  height: previewHeight,
                  child: CameraPreview(cameraController),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isLive ? 'Live' : 'Ready',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed: _clearResult,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear'),
                      ),
                    ],
                  ),
                  const Spacer(),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 180,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.72),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.greenAccent.withOpacity(0.4),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Detected Letter',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          detectedLetter,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 52,
                            color: Colors.greenAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Result',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          recognizedText.isEmpty ? _idlePrompt : recognizedText,
                          style: const TextStyle(
                            fontSize: 28,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          prediction,
                          style: const TextStyle(
                            color: Colors.greenAccent,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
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
      ),
    );
  }
}
