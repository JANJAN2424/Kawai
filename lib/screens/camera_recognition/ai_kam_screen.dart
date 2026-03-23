import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:hand_landmarker/hand_landmarker.dart';
import 'hand_sign_detector.dart';

class AIKamScreen extends StatefulWidget {
  const AIKamScreen({super.key});

  @override
  State<AIKamScreen> createState() => _AIKamScreenState();
}

class _AIKamScreenState extends State<AIKamScreen>
    with TickerProviderStateMixin {
  CameraController? _cameraController;
  CameraDescription? _activeCamera;

  HandLandmarkerPlugin? _handPlugin;
  final HandSignDetector _signDetector = HandSignDetector();

  bool _isProcessing = false;
  String _detectedSign = '...';
  List<String> _signHistory = [];
  List<Offset> _landmarkPoints = [];
  Rect? _handBoundingBox;

  bool _isFrontCamera = true;

  /// Portrait-swapped sensor resolution.
  /// e.g. a 640×480 sensor becomes Size(480, 640) in portrait.
  Size _sensorSize = Size.zero;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  late AnimationController _signController;
  late Animation<double> _signAnim;

  String _lastAnimatedSign = '';

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _signController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _signAnim =
        CurvedAnimation(parent: _signController, curve: Curves.elasticOut);

    _initAll();
  }

  Future<void> _initAll() async {
    await _signDetector.initialize();
    await _initCamera();
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    _activeCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );
    _isFrontCamera =
        _activeCamera!.lensDirection == CameraLensDirection.front;

    _handPlugin = HandLandmarkerPlugin.create(
      numHands: 1,
      minHandDetectionConfidence: 0.3,
    );

    _cameraController = CameraController(
      _activeCamera!,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.yuv420
          : ImageFormatGroup.bgra8888,
    );

    await _cameraController!.initialize();

    if (mounted) {
      final prev = _cameraController!.value.previewSize!;
      // previewSize on Android is always landscape (width > height).
      // Swap to get portrait dimensions.
      _sensorSize = Size(prev.height, prev.width);
      setState(() {});
      _cameraController!.startImageStream(_processFrame);
    }
  }

  void _processFrame(CameraImage image) {
    if (_isProcessing || _handPlugin == null) return;
    _isProcessing = true;

    try {
      List<Hand> hands = [];

      final rotationsToTry =
          _isFrontCamera ? [270, 90, 0, 180] : [90, 270, 0, 180];

      for (final rotation in rotationsToTry) {
        try {
          final result = _handPlugin!.detect(image, rotation);
          if (result.isNotEmpty) {
            hands = result;
            break;
          }
        } catch (_) {}
      }

      if (hands.isEmpty) {
        if (mounted) {
          setState(() {
            _detectedSign = '...';
            _landmarkPoints = [];
            _handBoundingBox = null;
          });
        }
        _isProcessing = false;
        return;
      }

      final hand = hands.first;
      final landmarks = _extractLandmarksFlat(hand);
      final sign =
          _signDetector.isReady ? _signDetector.predict(landmarks) : '?';

      // Mirror x for front camera to match the mirrored preview
      final points = hand.landmarks.map((lm) {
        final dx = _isFrontCamera ? (1.0 - lm.x) : lm.x;
        return Offset(dx, lm.y);
      }).toList();

      // Bounding box in normalised [0,1] space
      double minX = 1.0, minY = 1.0, maxX = 0.0, maxY = 0.0;
      for (final p in points) {
        if (p.dx < minX) minX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy > maxY) maxY = p.dy;
      }
      const pad = 0.04;
      final bbox = Rect.fromLTRB(
        (minX - pad).clamp(0.0, 1.0),
        (minY - pad).clamp(0.0, 1.0),
        (maxX + pad).clamp(0.0, 1.0),
        (maxY + pad).clamp(0.0, 1.0),
      );

      if (mounted) {
        setState(() {
          _landmarkPoints = points;
          _handBoundingBox = bbox;
          _detectedSign = sign;

          if (sign != '?' && sign != '...') {
            if (_signHistory.isEmpty || _signHistory.last != sign) {
              _signHistory.add(sign);
              if (_signHistory.length > 20) _signHistory.removeAt(0);
            }
            if (_lastAnimatedSign != sign) {
              _lastAnimatedSign = sign;
              _signController.forward(from: 0);
            }
          }
        });
      }
    } catch (_) {}

    _isProcessing = false;
  }

  List<double> _extractLandmarksFlat(Hand hand) {
    final result = <double>[];
    for (final lm in hand.landmarks) {
      result.add(lm.x);
      result.add(lm.y);
      result.add(lm.z);
    }
    while (result.length < 63) result.add(0.0);
    return result.take(63).toList();
  }

  void _clearHistory() {
    setState(() => _signHistory.clear());
    _signDetector.reset();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _signController.dispose();
    _cameraController?.stopImageStream();
    _cameraController?.dispose();
    _signDetector.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isReady =
        _cameraController != null && _cameraController!.value.isInitialized;
    final sentence = _signHistory.join(' ');

    return Scaffold(
      backgroundColor: Colors.black,
      body: isReady ? _buildBody(sentence) : _buildLoading(),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Color(0xFF00E676)),
          SizedBox(height: 16),
          Text('Initializing camera…',
              style: TextStyle(color: Colors.white54, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildBody(String sentence) {
    return Stack(
      children: [
        // ── CAMERA PREVIEW ──────────────────────────────────────────
        Positioned.fill(
          child: FittedBox(
            fit: BoxFit.cover,
            alignment: Alignment.center,
            child: SizedBox(
              width: _cameraController!.value.previewSize!.height,
              height: _cameraController!.value.previewSize!.width,
              child: CameraPreview(_cameraController!),
            ),
          ),
        ),

        // ── HAND OVERLAY ────────────────────────────────────────────
        // LayoutBuilder gives us the real screen size so the painter can
        // replicate the exact BoxFit.cover scale + offset.
        if (_landmarkPoints.length == 21)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (_, constraints) => CustomPaint(
                painter: HandOverlayPainter(
                  points: _landmarkPoints,
                  boundingBox: _handBoundingBox,
                  sign: _detectedSign,
                  sensorSize: _sensorSize,
                  screenSize: Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  ),
                ),
              ),
            ),
          ),

        // ── DARK GRADIENT HEADER ────────────────────────────────────
        Positioned(
          top: 0, left: 0, right: 0,
          child: Container(
            height: 130,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black87, Colors.transparent],
              ),
            ),
          ),
        ),

        // ── DARK GRADIENT FOOTER ────────────────────────────────────
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: Container(
            height: 220,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black87, Colors.transparent],
              ),
            ),
          ),
        ),

        // ── TOP BAR ─────────────────────────────────────────────────
        Positioned(
          top: MediaQuery.of(context).padding.top + 12,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _circleButton(
                icon: Icons.arrow_back_ios_new_rounded,
                onTap: () => Navigator.of(context).pop(),
              ),
              const Column(
                children: [
                  Text('AI Kam',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      )),
                  Text('Sign Language Detector',
                      style: TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          letterSpacing: 0.5)),
                ],
              ),
              ScaleTransition(
                scale: _signAnim,
                child: AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, child) => Transform.scale(
                    scale: _landmarkPoints.isNotEmpty ? _pulseAnim.value : 1.0,
                    child: child,
                  ),
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _landmarkPoints.isNotEmpty
                          ? const Color(0xFF00E676).withOpacity(0.15)
                          : Colors.white12,
                      border: Border.all(
                        color: _landmarkPoints.isNotEmpty
                            ? const Color(0xFF00E676)
                            : Colors.white24,
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        _detectedSign == '...' ? '?' : _detectedSign,
                        style: TextStyle(
                          color: _landmarkPoints.isNotEmpty
                              ? const Color(0xFF00E676)
                              : Colors.white38,
                          fontSize: _detectedSign.length > 1 ? 14 : 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // ── NO HAND HINT ─────────────────────────────────────────────
        if (_landmarkPoints.isEmpty)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.back_hand_outlined,
                    color: Colors.white24, size: 48),
                SizedBox(height: 10),
                Text('Show your hand to the camera',
                    style:
                        TextStyle(color: Colors.white38, fontSize: 15)),
              ],
            ),
          ),

        // ── SENTENCE OUTPUT ──────────────────────────────────────────
        Positioned(
          bottom: 110,
          left: 16,
          right: 16,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.55),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _landmarkPoints.isNotEmpty
                          ? const Color(0xFF00E676)
                          : Colors.white24,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text('Live Translation',
                      style: TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          letterSpacing: 0.8)),
                ]),
                const SizedBox(height: 8),
                Text(
                  sentence.isEmpty ? '—' : sentence,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── SIGN CHIPS ───────────────────────────────────────────────
        Positioned(
          bottom: 68,
          left: 16,
          right: 16,
          child: SizedBox(
            height: 36,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _signHistory.length,
              itemBuilder: (_, i) {
                final isLast = i == _signHistory.length - 1;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: isLast
                        ? const Color(0xFF00E676).withOpacity(0.2)
                        : Colors.white12,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isLast
                          ? const Color(0xFF00E676).withOpacity(0.6)
                          : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    _signHistory[i],
                    style: TextStyle(
                      color: isLast
                          ? const Color(0xFF00E676)
                          : Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        // ── BOTTOM CONTROLS ──────────────────────────────────────────
        Positioned(
          bottom: 18,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _labeledButton(
                  icon: Icons.delete_sweep_rounded,
                  label: 'Clear',
                  onTap: _clearHistory),
              _labeledButton(
                  icon: Icons.flip_camera_ios_rounded,
                  label: 'Flip',
                  onTap: _flipCamera),
              _labeledButton(
                  icon: Icons.info_outline_rounded,
                  label: 'Info',
                  onTap: _showInfo),
            ],
          ),
        ),
      ],
    );
  }

  // ── Actions ──────────────────────────────────────────────────────

  Future<void> _flipCamera() async {
    final cameras = await availableCameras();
    if (cameras.length < 2) return;

    await _cameraController?.stopImageStream();
    await _cameraController?.dispose();

    _activeCamera = cameras.firstWhere(
      (c) => c.lensDirection !=
          (_isFrontCamera
              ? CameraLensDirection.front
              : CameraLensDirection.back),
      orElse: () => cameras.first,
    );
    _isFrontCamera =
        _activeCamera!.lensDirection == CameraLensDirection.front;

    _cameraController = CameraController(
      _activeCamera!,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.yuv420
          : ImageFormatGroup.bgra8888,
    );

    await _cameraController!.initialize();
    if (mounted) {
      final prev = _cameraController!.value.previewSize!;
      _sensorSize = Size(prev.height, prev.width);
      setState(() {});
      _cameraController!.startImageStream(_processFrame);
    }
  }

  void _showInfo() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('How to use AI Kam',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            Text(
              '• Hold your hand clearly in front of the camera.\n'
              '• Keep your hand within the green bounding box.\n'
              '• Signs are detected automatically — no button needed.\n'
              '• Use Clear to reset the translation.\n'
              '• Flip to switch between front and back camera.',
              style: TextStyle(
                  color: Colors.white70, height: 1.8, fontSize: 14),
            ),
            SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _circleButton(
      {required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white12,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }

  Widget _labeledButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white12,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 4),
          Text(label,
              style:
                  const TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// HAND OVERLAY PAINTER
// ─────────────────────────────────────────────────────────────────────────────

/// Holds the BoxFit.cover scale factor and top-left offset.
class _CoverTransform {
  final double scale;
  final Offset offset;
  const _CoverTransform({required this.scale, required this.offset});
}

class HandOverlayPainter extends CustomPainter {
  final List<Offset> points;   // normalised [0,1] landmark coords
  final Rect? boundingBox;     // normalised [0,1] bounding box
  final String sign;
  final Size sensorSize;       // portrait-swapped sensor resolution
  final Size screenSize;       // actual screen area

  const HandOverlayPainter({
    required this.points,
    required this.sensorSize,
    required this.screenSize,
    this.boundingBox,
    this.sign = '',
  });

  static const List<List<int>> _connections = [
    [0, 1], [1, 2], [2, 3], [3, 4],        // thumb
    [0, 5], [5, 6], [6, 7], [7, 8],        // index
    [0, 9], [9, 10], [10, 11], [11, 12],   // middle
    [0, 13], [13, 14], [14, 15], [15, 16], // ring
    [0, 17], [17, 18], [18, 19], [19, 20], // pinky
    [5, 9], [9, 13], [13, 17],             // palm
  ];

  static const List<int> _fingertips = [4, 8, 12, 16, 20];

  /// Replicates the BoxFit.cover transform:
  /// scale so the sensor fills the screen, then centre.
  _CoverTransform get _transform {
    if (sensorSize.isEmpty || screenSize.isEmpty) {
      return const _CoverTransform(scale: 1.0, offset: Offset.zero);
    }
    final scaleX = screenSize.width / sensorSize.width;
    final scaleY = screenSize.height / sensorSize.height;
    final scale = scaleX > scaleY ? scaleX : scaleY; // cover = max scale

    final scaledW = sensorSize.width * scale;
    final scaledH = sensorSize.height * scale;

    // Negative offset = image extends beyond screen edges (cropped)
    return _CoverTransform(
      scale: scale,
      offset: Offset(
        (screenSize.width - scaledW) / 2.0,
        (screenSize.height - scaledH) / 2.0,
      ),
    );
  }

  /// Convert a normalised landmark point → screen pixels.
  Offset _toScreen(Offset n) {
    final t = _transform;
    return Offset(
      n.dx * sensorSize.width * t.scale + t.offset.dx,
      n.dy * sensorSize.height * t.scale + t.offset.dy,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // ── Bounding box ────────────────────────────────────────────
    if (boundingBox != null) {
      final tl = _toScreen(boundingBox!.topLeft);
      final br = _toScreen(boundingBox!.bottomRight);
      final rect = Rect.fromLTRB(tl.dx, tl.dy, br.dx, br.dy);

      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFF00E676).withOpacity(0.08)
          ..style = PaintingStyle.fill,
      );
      _drawCornerBrackets(canvas, rect);
    }

    if (points.length != 21) return;

    // ── Skeleton lines ──────────────────────────────────────────
    final linePaint = Paint()
      ..color = const Color(0xFF00E676).withOpacity(0.80)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    for (final c in _connections) {
      canvas.drawLine(
        _toScreen(points[c[0]]),
        _toScreen(points[c[1]]),
        linePaint,
      );
    }

    // ── Joint dots ──────────────────────────────────────────────
    final dotPaint = Paint()
      ..color = Colors.white.withOpacity(0.9)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < points.length; i++) {
      if (_fingertips.contains(i) || i == 0) continue;
      canvas.drawCircle(_toScreen(points[i]), 3.5, dotPaint);
    }

    // ── Fingertip dots (glowing green) ──────────────────────────
    for (final i in _fingertips) {
      final p = _toScreen(points[i]);
      canvas.drawCircle(
        p, 10,
        Paint()
          ..color = const Color(0xFF00E676).withOpacity(0.18)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        p, 5,
        Paint()
          ..color = const Color(0xFF00E676)
          ..style = PaintingStyle.fill,
      );
    }

    // ── Wrist ───────────────────────────────────────────────────
    canvas.drawCircle(
      _toScreen(points[0]),
      6,
      Paint()
        ..color = const Color(0xFF00E676)
        ..style = PaintingStyle.fill,
    );
  }

  void _drawCornerBrackets(Canvas canvas, Rect rect) {
    const len = 20.0;
    final paint = Paint()
      ..color = const Color(0xFF00E676)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;

    canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(len, 0), paint);
    canvas.drawLine(rect.topLeft, rect.topLeft + const Offset(0, len), paint);

    canvas.drawLine(rect.topRight, rect.topRight - const Offset(len, 0), paint);
    canvas.drawLine(rect.topRight, rect.topRight + const Offset(0, len), paint);

    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + const Offset(len, 0), paint);
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft - const Offset(0, len), paint);

    canvas.drawLine(rect.bottomRight, rect.bottomRight - const Offset(len, 0), paint);
    canvas.drawLine(rect.bottomRight, rect.bottomRight - const Offset(0, len), paint);
  }

  @override
  bool shouldRepaint(covariant HandOverlayPainter old) =>
      old.points != points ||
      old.boundingBox != boundingBox ||
      old.sign != sign ||
      old.sensorSize != sensorSize ||
      old.screenSize != screenSize;
}