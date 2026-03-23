import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class HandSignDetector {
  Interpreter? _interpreter;
  List<String> _labels = [];
  bool isReady = false;

  // Stability buffer
  static const int _requiredConsecutive = 3;
  static const double _minConfidence = 0.70;

  final List<String> _recentPredictions = [];
  String _lastStableSign = '...';

  Future<void> initialize() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/hand_sign_model.tflite');

      debugPrint('[TFLite] Input shape:  ${_interpreter!.getInputTensor(0).shape}');
      debugPrint('[TFLite] Output shape: ${_interpreter!.getOutputTensor(0).shape}');
      debugPrint('[TFLite] Input type:   ${_interpreter!.getInputTensor(0).type}');

      final labelData = await rootBundle.loadString('assets/labels.txt');
      _labels = labelData.trim().split('\n').map((l) => l.trim()).toList();
      debugPrint('[TFLite] Labels (${_labels.length}): $_labels');

      isReady = true;
      debugPrint('[HandSignDetector] Ready.');
    } catch (e) {
      debugPrint('[HandSignDetector] Failed to initialize: $e');
    }
  }

  /// landmarks: flat list of 63 doubles [x0,y0,z0 ... x20,y20,z20]
  /// from MediaPipe Hand Landmark Detection (21 joints).
  String predict(List<double> landmarks) {
    if (!isReady || _interpreter == null) return '...';
    if (landmarks.length != 63) {
      debugPrint('[Predict] Expected 63 values, got ${landmarks.length}');
      return '...';
    }

    final normalized = _normalize(landmarks);

    final input = [normalized];
    final output = [List<double>.filled(_labels.length, 0.0)];

    try {
      _interpreter!.run(input, output);
    } catch (e) {
      debugPrint('[Predict] Inference error: $e');
      return '...';
    }

    final scores = output[0];
    final maxScore = scores.reduce((a, b) => a > b ? a : b);
    final maxIdx = scores.indexOf(maxScore);

    if (maxIdx < 0 || maxIdx >= _labels.length) return '?';
    final predicted = _labels[maxIdx];

    debugPrint('[Predict] $predicted (${(maxScore * 100).toStringAsFixed(1)}%)');

    if (maxScore < _minConfidence) {
      return _lastStableSign.isEmpty ? '?' : _lastStableSign;
    }

    _recentPredictions.add(predicted);
    if (_recentPredictions.length > _requiredConsecutive) {
      _recentPredictions.removeAt(0);
    }

    if (_recentPredictions.length == _requiredConsecutive &&
        _recentPredictions.every((s) => s == predicted)) {
      _lastStableSign = predicted;
      return predicted;
    }

    return _lastStableSign;
  }

  /// Normalize to wrist origin (landmark 0), scale by max absolute value.
  /// Matches standard MediaPipe hand sign training pipelines.
  List<double> _normalize(List<double> landmarks) {
    final wx = landmarks[0];
    final wy = landmarks[1];
    final wz = landmarks[2];

    final translated = <double>[];
    for (int i = 0; i < landmarks.length; i += 3) {
      translated.add(landmarks[i] - wx);
      translated.add(landmarks[i + 1] - wy);
      translated.add(landmarks[i + 2] - wz);
    }

    final maxVal = translated
        .map((v) => v.abs())
        .reduce((a, b) => a > b ? a : b);
    if (maxVal == 0) return translated;
    return translated.map((v) => v / maxVal).toList();
  }

  void reset() {
    _recentPredictions.clear();
    _lastStableSign = '...';
  }

  void dispose() {
    _interpreter?.close();
    isReady = false;
  }
}