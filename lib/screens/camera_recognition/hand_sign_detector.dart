import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:hand_landmarker/hand_landmarker.dart';
import 'package:image/image.dart' as img;

class HandImageCandidate {
  const HandImageCandidate({
    required this.tensor,
    required this.weight,
    required this.name,
  });

  final List<List<List<double>>> tensor;
  final double weight;
  final String name;
}

class HandFeatureCandidate {
  const HandFeatureCandidate({
    required this.vector,
    required this.weight,
    required this.name,
  });

  final List<double> vector;
  final double weight;
  final String name;
}

class HandSignDetector {
  static const int expectedLandmarkCount = 21;
  static const int landmarkCoordinateCount = expectedLandmarkCount * 3;
  static const int doubledLandmarkCoordinateCount = landmarkCoordinateCount * 2;
  static const double _primaryCropScale = 1.65;
  static const double _secondaryCropScale = 1.95;
  static const double _centerYOffsetFactor = 0.10;
  static const double _minimumCropFraction = 0.24;
  static const double _minimumRotationNormalization = 8.0;
  static const double _maximumRotationNormalization = 28.0;

  List<HandFeatureCandidate> buildLandmarkCandidates({
    required List<Landmark> landmarks,
    required int expectedInputLength,
  }) {
    if (landmarks.length != expectedLandmarkCount) {
      throw ArgumentError(
        'Expected $expectedLandmarkCount landmarks, got ${landmarks.length}.',
      );
    }

    final raw = _flattenLandmarks(landmarks);
    final mirroredRaw = _flattenLandmarks(landmarks, mirrorHorizontally: true);
    final relative = _translateToWristOrigin(raw);
    final mirroredRelative = _translateToWristOrigin(mirroredRaw);
    final normalizedRelative = _scaleNormalize(relative);
    final normalizedMirroredRelative = _scaleNormalize(mirroredRelative);
    final zeroPadding = List<double>.filled(landmarkCoordinateCount, 0.0);

    switch (expectedInputLength) {
      case landmarkCoordinateCount:
        return List<HandFeatureCandidate>.unmodifiable(<HandFeatureCandidate>[
          HandFeatureCandidate(
            vector: normalizedRelative,
            weight: 1.0,
            name: 'normalized_relative',
          ),
          HandFeatureCandidate(
            vector: normalizedMirroredRelative,
            weight: 0.94,
            name: 'normalized_relative_mirror',
          ),
          HandFeatureCandidate(
            vector: relative,
            weight: 0.82,
            name: 'relative',
          ),
          HandFeatureCandidate(
            vector: mirroredRelative,
            weight: 0.78,
            name: 'relative_mirror',
          ),
        ]);
      case doubledLandmarkCoordinateCount:
        // The trained model expects 126 float values. In practice these models
        // are commonly exported either as two 63-value feature blocks for the
        // same hand (for example raw + wrist-relative) or as a single-hand slot
        // plus an empty slot. We expose both layouts and let the live pipeline
        // choose the most confident match from the model itself.
        return List<HandFeatureCandidate>.unmodifiable(<HandFeatureCandidate>[
          HandFeatureCandidate(
            vector: <double>[...raw, ...normalizedRelative],
            weight: 1.0,
            name: 'raw_plus_normalized_relative',
          ),
          HandFeatureCandidate(
            vector: <double>[...mirroredRaw, ...normalizedMirroredRelative],
            weight: 0.94,
            name: 'raw_plus_normalized_relative_mirror',
          ),
          HandFeatureCandidate(
            vector: <double>[...raw, ...relative],
            weight: 0.84,
            name: 'raw_plus_relative',
          ),
          HandFeatureCandidate(
            vector: <double>[...mirroredRaw, ...mirroredRelative],
            weight: 0.80,
            name: 'raw_plus_relative_mirror',
          ),
          HandFeatureCandidate(
            vector: <double>[...normalizedRelative, ...raw],
            weight: 0.72,
            name: 'normalized_relative_plus_raw',
          ),
          HandFeatureCandidate(
            vector: <double>[...raw, ...zeroPadding],
            weight: 0.90,
            name: 'raw_plus_zeros',
          ),
          HandFeatureCandidate(
            vector: <double>[...zeroPadding, ...raw],
            weight: 0.88,
            name: 'zeros_plus_raw',
          ),
          HandFeatureCandidate(
            vector: <double>[...mirroredRaw, ...zeroPadding],
            weight: 0.84,
            name: 'raw_plus_zeros_mirror',
          ),
          HandFeatureCandidate(
            vector: <double>[...zeroPadding, ...mirroredRaw],
            weight: 0.82,
            name: 'zeros_plus_raw_mirror',
          ),
        ]);
      default:
        throw UnsupportedError(
          'Unsupported landmark model input length: $expectedInputLength.',
        );
    }
  }

  List<HandImageCandidate> buildImageCandidates({
    required CameraImage cameraImage,
    required List<Landmark> landmarks,
    required int rotationDegrees,
    required int inputWidth,
    required int inputHeight,
  }) {
    if (landmarks.length != expectedLandmarkCount) {
      throw ArgumentError(
        'Expected $expectedLandmarkCount landmarks, got ${landmarks.length}.',
      );
    }

    if (inputWidth <= 0 || inputHeight <= 0) {
      throw ArgumentError(
        'Invalid model input size: $inputWidth x $inputHeight.',
      );
    }

    final uprightImage = _rotateToUpright(
      _cameraImageToRgbImage(cameraImage),
      rotationDegrees,
    );

    final primaryCrop = _cropAroundHand(
      source: uprightImage,
      landmarks: landmarks,
      cropScale: _primaryCropScale,
    );
    final secondaryCrop = _cropAroundHand(
      source: uprightImage,
      landmarks: landmarks,
      cropScale: _secondaryCropScale,
    );

    final rotationCorrectionDegrees = _handRotationCorrectionDegrees(landmarks);
    final candidates = <HandImageCandidate>[
      HandImageCandidate(
        tensor: _imageToTensor(
          _resizeForModel(primaryCrop, width: inputWidth, height: inputHeight),
        ),
        weight: 1.0,
        name: 'primary',
      ),
      HandImageCandidate(
        tensor: _imageToTensor(
          img.flipHorizontal(
            _resizeForModel(
              img.Image.from(primaryCrop, noAnimation: true),
              width: inputWidth,
              height: inputHeight,
            ),
          ),
        ),
        weight: 0.93,
        name: 'primary_mirror',
      ),
    ];

    if (rotationCorrectionDegrees.abs() >= _minimumRotationNormalization) {
      final normalizedRotationDegrees = rotationCorrectionDegrees
          .clamp(-_maximumRotationNormalization, _maximumRotationNormalization)
          .toDouble();
      final normalizedCrop = _normalizeCropRotation(
        primaryCrop,
        normalizedRotationDegrees,
      );
      candidates.add(
        HandImageCandidate(
          tensor: _imageToTensor(
            _resizeForModel(
              normalizedCrop,
              width: inputWidth,
              height: inputHeight,
            ),
          ),
          weight: 0.88,
          name: 'primary_rotated',
        ),
      );
    }

    candidates.add(
      HandImageCandidate(
        tensor: _imageToTensor(
          _resizeForModel(
            secondaryCrop,
            width: inputWidth,
            height: inputHeight,
          ),
        ),
        weight: 0.82,
        name: 'secondary',
      ),
    );

    return List<HandImageCandidate>.unmodifiable(candidates);
  }

  List<double> _flattenLandmarks(
    List<Landmark> landmarks, {
    bool mirrorHorizontally = false,
  }) {
    final flattened = <double>[];

    for (final landmark in landmarks) {
      final x = mirrorHorizontally ? (1.0 - landmark.x) : landmark.x;
      flattened.add(_clampDouble(x.toDouble(), 0.0, 1.0));
      flattened.add(_clampDouble(landmark.y.toDouble(), 0.0, 1.0));
      flattened.add(landmark.z.isFinite ? landmark.z.toDouble() : 0.0);
    }

    return List<double>.unmodifiable(flattened);
  }

  List<double> _translateToWristOrigin(List<double> flattenedLandmarks) {
    if (flattenedLandmarks.length != landmarkCoordinateCount) {
      throw ArgumentError(
        'Expected $landmarkCoordinateCount landmark coordinates, got '
        '${flattenedLandmarks.length}.',
      );
    }

    final wristX = flattenedLandmarks[0];
    final wristY = flattenedLandmarks[1];
    final wristZ = flattenedLandmarks[2];
    final relative = <double>[];

    for (var index = 0; index < flattenedLandmarks.length; index += 3) {
      relative.add(flattenedLandmarks[index] - wristX);
      relative.add(flattenedLandmarks[index + 1] - wristY);
      relative.add(flattenedLandmarks[index + 2] - wristZ);
    }

    return List<double>.unmodifiable(relative);
  }

  List<double> _scaleNormalize(List<double> values) {
    if (values.isEmpty) {
      return const <double>[];
    }

    final maxMagnitude = values
        .map((value) => value.abs())
        .reduce((left, right) => left > right ? left : right);

    if (maxMagnitude == 0.0) {
      return List<double>.unmodifiable(values);
    }

    return List<double>.unmodifiable(
      values.map((value) => value / maxMagnitude),
    );
  }

  img.Image _cameraImageToRgbImage(CameraImage cameraImage) {
    if (cameraImage.planes.length < 3) {
      throw UnsupportedError(
        'Unsupported camera image format with ${cameraImage.planes.length} planes.',
      );
    }

    final width = cameraImage.width;
    final height = cameraImage.height;
    final yPlane = cameraImage.planes[0];
    final uPlane = cameraImage.planes[1];
    final vPlane = cameraImage.planes[2];
    final rgbImage = img.Image(width: width, height: height);

    final yBytes = yPlane.bytes;
    final uBytes = uPlane.bytes;
    final vBytes = vPlane.bytes;
    final yRowStride = yPlane.bytesPerRow;
    final yPixelStride = yPlane.bytesPerPixel ?? 1;
    final uRowStride = uPlane.bytesPerRow;
    final uPixelStride = uPlane.bytesPerPixel ?? 1;
    final vRowStride = vPlane.bytesPerRow;
    final vPixelStride = vPlane.bytesPerPixel ?? 1;

    for (var y = 0; y < height; y++) {
      final uvRow = y ~/ 2;
      for (var x = 0; x < width; x++) {
        final uvColumn = x ~/ 2;
        final yIndex = (y * yRowStride) + (x * yPixelStride);
        final uIndex = (uvRow * uRowStride) + (uvColumn * uPixelStride);
        final vIndex = (uvRow * vRowStride) + (uvColumn * vPixelStride);

        final yValue = yBytes[_clampIndex(yIndex, yBytes.length)];
        final uValue = uBytes[_clampIndex(uIndex, uBytes.length)];
        final vValue = vBytes[_clampIndex(vIndex, vBytes.length)];

        final rgb = _yuvToRgb(yValue, uValue, vValue);
        rgbImage.setPixelRgba(x, y, rgb.$1, rgb.$2, rgb.$3, 255);
      }
    }

    return rgbImage;
  }

  img.Image _rotateToUpright(img.Image source, int rotationDegrees) {
    final normalizedRotation = ((rotationDegrees % 360) + 360) % 360;
    if (normalizedRotation == 0) {
      return source;
    }

    return img.copyRotate(source, angle: normalizedRotation);
  }

  img.Image _cropAroundHand({
    required img.Image source,
    required List<Landmark> landmarks,
    required double cropScale,
  }) {
    final width = source.width.toDouble();
    final height = source.height.toDouble();
    var minX = 1.0;
    var minY = 1.0;
    var maxX = 0.0;
    var maxY = 0.0;

    for (final landmark in landmarks) {
      final x = landmark.x.clamp(0.0, 1.0).toDouble();
      final y = landmark.y.clamp(0.0, 1.0).toDouble();
      if (x < minX) {
        minX = x;
      }
      if (x > maxX) {
        maxX = x;
      }
      if (y < minY) {
        minY = y;
      }
      if (y > maxY) {
        maxY = y;
      }
    }

    final boxWidth = (maxX - minX) * width;
    final boxHeight = (maxY - minY) * height;
    final minimumCropSize = math.min(width, height) * _minimumCropFraction;
    final cropSize = math.min(
      math.max(math.max(boxWidth, boxHeight) * cropScale, minimumCropSize),
      math.min(width, height),
    );

    final centerX = ((minX + maxX) / 2.0) * width;
    final centerY =
        (((minY + maxY) / 2.0) + ((maxY - minY) * _centerYOffsetFactor)) *
        height;

    final left = _clampDouble(
      centerX - (cropSize / 2.0),
      0.0,
      width - cropSize,
    );
    final top = _clampDouble(
      centerY - (cropSize / 2.0),
      0.0,
      height - cropSize,
    );
    final cropRect = _CropRect.fromSquare(
      left: left,
      top: top,
      size: cropSize,
      maxWidth: source.width,
      maxHeight: source.height,
    );

    return img.copyCrop(
      source,
      x: cropRect.x,
      y: cropRect.y,
      width: cropRect.width,
      height: cropRect.height,
    );
  }

  double _handRotationCorrectionDegrees(List<Landmark> landmarks) {
    final wrist = landmarks.first;
    final anchor = landmarks[9];
    final angleRadians = math.atan2(anchor.y - wrist.y, anchor.x - wrist.x);
    final angleDegrees = angleRadians * 180.0 / math.pi;
    return -90.0 - angleDegrees;
  }

  img.Image _normalizeCropRotation(img.Image source, double angleDegrees) {
    final rotated = img.copyRotate(
      source,
      angle: angleDegrees,
      interpolation: img.Interpolation.linear,
    );
    return _cropToCenteredSquare(rotated);
  }

  img.Image _cropToCenteredSquare(img.Image source) {
    final squareSize = math.min(source.width, source.height);
    final left = ((source.width - squareSize) / 2).round();
    final top = ((source.height - squareSize) / 2).round();

    return img.copyCrop(
      source,
      x: left,
      y: top,
      width: squareSize,
      height: squareSize,
    );
  }

  img.Image _resizeForModel(
    img.Image source, {
    required int width,
    required int height,
  }) {
    return img.copyResize(
      source,
      width: width,
      height: height,
      interpolation: img.Interpolation.linear,
    );
  }

  List<List<List<double>>> _imageToTensor(img.Image image) {
    return List<List<List<double>>>.generate(
      image.height,
      (y) => List<List<double>>.generate(image.width, (x) {
        final pixel = image.getPixel(x, y);
        return <double>[pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
      }, growable: false),
      growable: false,
    );
  }

  (int, int, int) _yuvToRgb(int y, int u, int v) {
    final yValue = y.toDouble();
    final uShifted = u.toDouble() - 128.0;
    final vShifted = v.toDouble() - 128.0;

    final red = yValue + (1.402 * vShifted);
    final green = yValue - (0.344136 * uShifted) - (0.714136 * vShifted);
    final blue = yValue + (1.772 * uShifted);

    return (_clampColor(red), _clampColor(green), _clampColor(blue));
  }

  int _clampColor(double value) {
    if (value <= 0.0) {
      return 0;
    }
    if (value >= 255.0) {
      return 255;
    }
    return value.round();
  }

  int _clampIndex(int index, int length) {
    if (length <= 0) {
      return 0;
    }
    if (index < 0) {
      return 0;
    }
    if (index >= length) {
      return length - 1;
    }
    return index;
  }

  double _clampDouble(double value, double minValue, double maxValue) {
    if (value < minValue) {
      return minValue;
    }
    if (value > maxValue) {
      return maxValue;
    }
    return value;
  }
}

class _CropRect {
  const _CropRect({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory _CropRect.fromSquare({
    required double left,
    required double top,
    required double size,
    required int maxWidth,
    required int maxHeight,
  }) {
    final clampedSize = math.max(
      1,
      math.min(size.round(), math.min(maxWidth, maxHeight)),
    );
    final maxLeft = math.max(0, maxWidth - clampedSize);
    final maxTop = math.max(0, maxHeight - clampedSize);

    return _CropRect(
      x: left.round().clamp(0, maxLeft).toInt(),
      y: top.round().clamp(0, maxTop).toInt(),
      width: clampedSize,
      height: clampedSize,
    );
  }

  final int x;
  final int y;
  final int width;
  final int height;
}
