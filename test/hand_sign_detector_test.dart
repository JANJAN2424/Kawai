import 'package:flutter_test/flutter_test.dart';
import 'package:hand_landmarker/hand_landmarker.dart';
import 'package:kamai/screens/camera_recognition/hand_sign_detector.dart';

void main() {
  group('HandSignDetector landmark candidates', () {
    final detector = HandSignDetector();
    final sampleLandmarks = List<Landmark>.generate(21, (index) {
      final x = 0.14 + ((index % 4) * 0.11);
      final y = 0.20 + ((index ~/ 4) * 0.08);
      final z = -0.01 * index;
      return Landmark(x, y, z);
    }, growable: false);

    test('builds normalized 63-value candidates', () {
      final candidates = detector.buildLandmarkCandidates(
        landmarks: sampleLandmarks,
        expectedInputLength: HandSignDetector.landmarkCoordinateCount,
      );

      expect(candidates, isNotEmpty);
      expect(candidates.first.name, 'normalized_relative');

      for (final candidate in candidates) {
        expect(
          candidate.vector,
          hasLength(HandSignDetector.landmarkCoordinateCount),
        );
        expect(candidate.vector.every((value) => value.isFinite), isTrue);
      }

      final primary = candidates.first.vector;
      expect(primary[0], 0.0);
      expect(primary[1], 0.0);
      expect(primary[2], 0.0);
    });

    test('builds raw plus normalized 126-value candidates', () {
      final candidates = detector.buildLandmarkCandidates(
        landmarks: sampleLandmarks,
        expectedInputLength: HandSignDetector.landmarkCoordinateCount * 2,
      );

      expect(candidates, isNotEmpty);
      expect(candidates.first.name, 'raw_plus_normalized_relative');

      final primary = candidates.first.vector;
      expect(primary, hasLength(HandSignDetector.landmarkCoordinateCount * 2));
      expect(primary[0], closeTo(sampleLandmarks.first.x, 1e-9));
      expect(primary[1], closeTo(sampleLandmarks.first.y, 1e-9));
      expect(primary[2], closeTo(sampleLandmarks.first.z, 1e-9));
      expect(primary[63], 0.0);
      expect(primary[64], 0.0);
      expect(primary[65], 0.0);
    });

    test('rejects unsupported landmark input lengths', () {
      expect(
        () => detector.buildLandmarkCandidates(
          landmarks: sampleLandmarks,
          expectedInputLength: 42,
        ),
        throwsUnsupportedError,
      );
    });
  });
}
