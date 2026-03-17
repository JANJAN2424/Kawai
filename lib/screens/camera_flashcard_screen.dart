import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:camera/camera.dart';
import 'package:kamai/models/flashcard_models.dart';
import 'package:kamai/services/base44_service.dart';

class CameraFlashcardScreen extends StatefulWidget {
  final String difficulty;

  const CameraFlashcardScreen({
    super.key,
    required this.difficulty,
  });

  @override
  State<CameraFlashcardScreen> createState() => _CameraFlashcardScreenState();
}

class _CameraFlashcardScreenState extends State<CameraFlashcardScreen>
    with WidgetsBindingObserver {
  late CameraController _cameraController;
  bool _isCameraInitialized = false;
  bool _isProcessing = false;
  List<Flashcard> _flashcards = [];
  int _currentCardIndex = 0;
  int _correctCount = 0;
  int _totalAttempts = 0;
  late FirebaseAuth _auth;

  // UI State
  bool _isLoading = true;
  bool _showResult = false;
  HandSignRecognitionResponse? _lastResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _auth = FirebaseAuth.instance;
    _initializeApp();
  }

  void _initializeApp() async {
    try {
      // Initialize Base44 service
      await Base44Service.initialize();

      // Load flashcards
      await _loadFlashcards();

      // Initialize camera
      await _initializeCamera();
    } catch (e) {
      print('❌ Error initializing app: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _loadFlashcards() async {
    try {
      final userId = _auth.currentUser?.uid ?? '';
      _flashcards = await Base44Service.getRandomFlashcards(
        difficulty: widget.difficulty,
        userId: userId,
        count: 5,
      );

      if (_flashcards.isEmpty) {
        print('⚠️ No flashcards found, using demo flashcards');
        _flashcards = _getDemoFlashcards();
      }

      setState(() => _isLoading = false);
      print('✅ Loaded ${_flashcards.length} flashcards');
    } catch (e) {
      print('❌ Error loading flashcards: $e');
      setState(() => _isLoading = false);
    }
  }

  List<Flashcard> _getDemoFlashcards() {
    // Demo flashcards if Base44 is not available
    return [
      Flashcard(
        id: '1',
        word: 'HELLO',
        difficulty: widget.difficulty,
        description: 'A greeting',
        createdAt: DateTime.now(),
        isActive: true,
      ),
      Flashcard(
        id: '2',
        word: 'THANK',
        difficulty: widget.difficulty,
        description: 'Expression of gratitude',
        createdAt: DateTime.now(),
        isActive: true,
      ),
      Flashcard(
        id: '3',
        word: 'FRIEND',
        difficulty: widget.difficulty,
        description: 'A close person',
        createdAt: DateTime.now(),
        isActive: true,
      ),
      Flashcard(
        id: '4',
        word: 'HAPPY',
        difficulty: widget.difficulty,
        description: 'Feeling joy',
        createdAt: DateTime.now(),
        isActive: true,
      ),
      Flashcard(
        id: '5',
        word: 'LEARN',
        difficulty: widget.difficulty,
        description: 'To acquire knowledge',
        createdAt: DateTime.now(),
        isActive: true,
      ),
    ];
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('No cameras available');
      }

      // Use front camera for hand signs
      final frontCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras[0],
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      await _cameraController.initialize();

      if (mounted) {
        setState(() => _isCameraInitialized = true);
      }
      print('✅ Camera initialized successfully');
    } catch (e) {
      print('❌ Error initializing camera: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera error: $e')),
        );
      }
    }
  }

  Future<void> _captureAndRecognize() async {
    if (_isProcessing || !_isCameraInitialized) return;

    setState(() => _isProcessing = true);

    try {
      // Capture image
      final XFile imageFile = await _cameraController.takePicture();
      final bytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(bytes);

      // Send to Base44 for recognition
      final userId = _auth.currentUser?.uid ?? '';
      final currentCard = _flashcards[_currentCardIndex];

      final result = await Base44Service.recognizeHandSign(
        imageBase64: base64Image,
        word: currentCard.word,
        difficulty: widget.difficulty,
        userId: userId,
      );

      if (result != null) {
        setState(() {
          _lastResult = result;
          _showResult = true;
          _totalAttempts++;

          if (result.recognized) {
            _correctCount++;
          }
        });

        // Save result to Base44 and Firebase
        await _saveFlashcardResult(result, currentCard);

        // Show result for 2 seconds, then move to next
        await Future.delayed(const Duration(seconds: 2));

        if (mounted) {
          _nextFlashcard();
        }
      }
    } catch (e) {
      print('❌ Error capturing image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Capture error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _saveFlashcardResult(
    HandSignRecognitionResponse result,
    Flashcard flashcard,
  ) async {
    try {
      final userId = _auth.currentUser?.uid ?? '';

      // Save to Base44
      await Base44Service.saveFlashcardResult(
        userId: userId,
        flashcardId: flashcard.id,
        word: flashcard.word,
        difficulty: flashcard.difficulty,
        recognized: result.recognized,
        confidence: result.confidence,
        timeSpent: 5, // Placeholder, could track actual time
      );

      print('✅ Result saved to Base44');
    } catch (e) {
      print('❌ Error saving result: $e');
    }
  }

  void _nextFlashcard() {
    setState(() {
      _showResult = false;
      _lastResult = null;
    });

    if (_currentCardIndex < _flashcards.length - 1) {
      setState(() => _currentCardIndex++);
    } else {
      // Session complete
      _showSessionCompleteDialog();
    }
  }

  void _showSessionCompleteDialog() {
    final accuracy = _totalAttempts > 0
        ? ((_correctCount / _totalAttempts) * 100).toStringAsFixed(1)
        : '0.0';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Session Complete! 🎉'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF00782B).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    '$_correctCount / $_totalAttempts',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF00782B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$accuracy% Accuracy',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey[700],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Done'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _resetSession();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00782B),
            ),
            child: const Text(
              'Try Again',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _resetSession() {
    setState(() {
      _currentCardIndex = 0;
      _correctCount = 0;
      _totalAttempts = 0;
      _showResult = false;
      _lastResult = null;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Loading Flashcards...'),
          backgroundColor: const Color(0xFF00782B),
        ),
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00782B)),
          ),
        ),
      );
    }

    if (_flashcards.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('No Flashcards Available'),
          backgroundColor: const Color(0xFF00782B),
        ),
        body: const Center(
          child: Text('No flashcards found for this difficulty level.'),
        ),
      );
    }

    final currentCard = _flashcards[_currentCardIndex];
    final progress = (_currentCardIndex + 1) / _flashcards.length;

    return WillPopScope(
      onWillPop: () async {
        if (_totalAttempts > 0) {
          final shouldExit = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Exit Session?'),
              content: const Text('Your progress will be lost.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Continue'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Exit'),
                ),
              ],
            ),
          );
          return shouldExit ?? false;
        }
        return true;
      },
      child: Scaffold(
        body: Stack(
          children: [
            // Camera preview
            if (_isCameraInitialized)
              Positioned.fill(
                child: CameraPreview(_cameraController),
              ),
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.3),
              ),
            ),

            // Header
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.black.withOpacity(0.5),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: const Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          Text(
                            'Card ${_currentCardIndex + 1}/${_flashcards.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Score: $_correctCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: Colors.white30,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _getDifficultyColor(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Center: Flashcard display
            Positioned(
              top: MediaQuery.of(context).size.height * 0.15,
              left: 20,
              right: 20,
              child: Column(
                children: [
                  const Text(
                    'Perform the sign for:',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Text(
                          currentCard.word,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 56,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF00782B),
                            letterSpacing: 2,
                          ),
                        ),
                        if (currentCard.description != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            currentCard.description!,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[700],
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Bottom: Capture button and result display
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Container(
                  color: Colors.black.withOpacity(0.6),
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  child: Column(
                    children: [
                      // Result display
                      if (_showResult && _lastResult != null) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _lastResult!.recognized
                                ? Colors.green.withOpacity(0.9)
                                : Colors.red.withOpacity(0.9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Text(
                                _lastResult!.message,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${_lastResult!.confidence}% Confidence',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Capture button
                      if (!_showResult)
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton.icon(
                            onPressed: _isProcessing ? null : _captureAndRecognize,
                            icon: _isProcessing
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(
                                              Colors.white),
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.camera),
                            label: Text(
                              _isProcessing
                                  ? 'Processing...'
                                  : 'Perform & Capture',
                              style: const TextStyle(fontSize: 16),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF00782B),
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.grey,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getDifficultyColor() {
    switch (widget.difficulty) {
      case 'easy':
        return const Color(0xFF4CAF50);
      case 'medium':
        return const Color(0xFFFFC107);
      case 'hard':
        return const Color(0xFFE53935);
      default:
        return const Color(0xFF00782B);
    }
  }
}
