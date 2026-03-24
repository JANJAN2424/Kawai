import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class PredictionResult {
  const PredictionResult({
    required this.index,
    required this.label,
    required this.confidence,
    required this.isTargetLetter,
  });

  final int index;
  final String label;
  final double confidence;
  final bool isTargetLetter;

  String get displayText =>
      'Sign: $label (${(confidence * 100).toStringAsFixed(1)}%)';
}

class TFLiteService {
  static const Set<String> _excludedLabels = <String>{'J', 'Z'};
  static const String _extraLabelPrefix = '__EXTRA_CLASS_';
  static const List<String> _aslAlphabetExtras = <String>[
    'DEL',
    'NOTHING',
    'SPACE',
  ];

  Interpreter? _interpreter;
  List<String> labels = <String>[];
  List<String> _resolvedLabels = <String>[];

  bool get isLoaded => _interpreter != null;

  List<int>? get inputShape => _interpreter?.getInputTensor(0).shape;
  List<int>? get outputShape => _interpreter?.getOutputTensor(0).shape;

  int? get expectedInputLength {
    final shape = inputShape;
    if (shape == null) {
      return null;
    }
    return _elementsPerSample(shape);
  }

  int? get inputHeight {
    final shape = inputShape;
    if (shape == null || shape.length < 4) {
      return null;
    }
    return shape[1];
  }

  int? get inputWidth {
    final shape = inputShape;
    if (shape == null || shape.length < 4) {
      return null;
    }
    return shape[2];
  }

  int? get inputChannels {
    final shape = inputShape;
    if (shape == null || shape.length < 4) {
      return null;
    }
    return shape[3];
  }

  int? get outputLength {
    final shape = outputShape;
    if (shape == null) {
      return null;
    }
    return _elementsPerSample(shape);
  }

  bool get expectsImageInput {
    final shape = inputShape;
    return shape != null && shape.length == 4;
  }

  Future<void> loadModel() async {
    if (isLoaded) {
      return;
    }

    final options = InterpreterOptions()..threads = 4;
    _interpreter = await Interpreter.fromAsset(
      'assets/models/hand_sign_model.tflite',
      options: options,
    );

    final labelData = await rootBundle.loadString('assets/models/labels.txt');
    labels = labelData
        .split('\n')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
    _resolvedLabels = _buildResolvedLabels(
      labelCount: labels.length,
      outputLength: outputLength ?? labels.length,
    );

    debugPrint('Model loaded');
    debugPrint('Labels (${labels.length}): $labels');
    debugPrint('Resolved labels (${_resolvedLabels.length}): $_resolvedLabels');
    debugPrint('Input shape: ${_interpreter!.getInputTensor(0).shape}');
    debugPrint('Output shape: ${_interpreter!.getOutputTensor(0).shape}');
  }

  List<double> runModel(List<double> input) {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('The TFLite model has not been loaded yet.');
    }

    final inputShape = interpreter.getInputTensor(0).shape;
    final expectedInputLength = _elementsPerSample(inputShape);
    if (input.length != expectedInputLength) {
      throw ArgumentError(
        'Expected $expectedInputLength input values, got ${input.length}.',
      );
    }

    final outputShape = interpreter.getOutputTensor(0).shape;
    final outputLength = _elementsPerSample(outputShape);
    final output = <List<double>>[List<double>.filled(outputLength, 0.0)];

    interpreter.run(<List<double>>[input], output);
    return List<double>.from(output.first);
  }

  List<double> runImageModel(List<List<List<double>>> imageTensor) {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('The TFLite model has not been loaded yet.');
    }

    final shape = interpreter.getInputTensor(0).shape;
    if (shape.length != 4) {
      throw UnsupportedError(
        'Current model expects a non-image input with shape $shape.',
      );
    }

    final expectedHeight = shape[1];
    final expectedWidth = shape[2];
    final expectedChannels = shape[3];

    if (imageTensor.length != expectedHeight) {
      throw ArgumentError(
        'Expected image height $expectedHeight, got ${imageTensor.length}.',
      );
    }

    for (final row in imageTensor) {
      if (row.length != expectedWidth) {
        throw ArgumentError(
          'Expected image width $expectedWidth, got ${row.length}.',
        );
      }

      for (final pixel in row) {
        if (pixel.length != expectedChannels) {
          throw ArgumentError(
            'Expected $expectedChannels channels, got ${pixel.length}.',
          );
        }
      }
    }

    final outputShape = interpreter.getOutputTensor(0).shape;
    final flattenedOutputLength = _elementsPerSample(outputShape);
    final output = <List<double>>[
      List<double>.filled(flattenedOutputLength, 0.0),
    ];

    final input = <List<List<List<double>>>>[imageTensor];
    interpreter.run(input, output);
    return List<double>.from(output.first);
  }

  PredictionResult getPredictionResult(
    List<double> output, {
    bool lettersOnly = true,
  }) {
    final topPrediction = getTopPrediction(output, lettersOnly: lettersOnly);
    if (topPrediction != null) {
      return topPrediction;
    }

    return const PredictionResult(
      index: -1,
      label: 'Unknown',
      confidence: 0.0,
      isTargetLetter: false,
    );
  }

  PredictionResult? getTopPrediction(
    List<double> output, {
    bool lettersOnly = false,
  }) {
    final ranked = getRankedPredictions(
      output,
      topK: 1,
      lettersOnly: lettersOnly,
    );
    return ranked.isEmpty ? null : ranked.first;
  }

  List<PredictionResult> getRankedPredictions(
    List<double> output, {
    int topK = 3,
    bool lettersOnly = true,
  }) {
    if (output.isEmpty || topK <= 0) {
      return const <PredictionResult>[];
    }

    final rankedIndices = List<int>.generate(output.length, (index) => index)
      ..sort((left, right) => output[right].compareTo(output[left]));

    final results = <PredictionResult>[];
    for (final index in rankedIndices) {
      final label = _labelForIndex(index);
      final isTargetLetter = isTargetLabel(label);
      if (lettersOnly && !isTargetLetter) {
        continue;
      }

      results.add(
        PredictionResult(
          index: index,
          label: label,
          confidence: output[index],
          isTargetLetter: isTargetLetter,
        ),
      );

      if (results.length >= topK) {
        break;
      }
    }

    return results;
  }

  bool isTargetLabel(String label) {
    final normalized = label.trim().toUpperCase();
    if (normalized.length != 1) {
      return false;
    }

    final codeUnit = normalized.codeUnitAt(0);
    final isAlphabet = codeUnit >= 65 && codeUnit <= 90;
    if (!isAlphabet) {
      return false;
    }

    return !_excludedLabels.contains(normalized);
  }

  double getConfidence(List<double> output) {
    if (output.isEmpty) {
      return 0.0;
    }

    return output.reduce((left, right) => left > right ? left : right);
  }

  String _labelForIndex(int index) {
    if (index < _resolvedLabels.length) {
      return _resolvedLabels[index];
    }
    return '$_extraLabelPrefix$index';
  }

  List<String> _buildResolvedLabels({
    required int labelCount,
    required int outputLength,
  }) {
    final resolved = List<String>.from(labels, growable: true);
    final extraLabels = _defaultExtraLabelsForCount(outputLength - labelCount);
    for (var index = labelCount; index < outputLength; index++) {
      final extraIndex = index - labelCount;
      resolved.add(
        extraIndex < extraLabels.length
            ? extraLabels[extraIndex]
            : '$_extraLabelPrefix$index',
      );
    }
    return List<String>.unmodifiable(resolved);
  }

  List<String> _defaultExtraLabelsForCount(int extraCount) {
    if (labels.length == 26 && extraCount == _aslAlphabetExtras.length) {
      return _aslAlphabetExtras;
    }

    return const <String>[];
  }

  int _elementsPerSample(List<int> shape) {
    final dimensions = shape.length > 1 ? shape.skip(1) : shape;
    return dimensions.fold<int>(1, (product, dimension) => product * dimension);
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}
