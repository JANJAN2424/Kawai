import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kamai/models/flashcard_models.dart';
import 'package:kamai/services/flux_service.dart';
import 'dart:async';

class CameraFlashcardScreen extends StatefulWidget {
  final String? difficulty;
  final String? language; // 'ASL' or 'FSL'

  const CameraFlashcardScreen({
    super.key,
    this.difficulty,
    this.language,
  });

  @override
  State<CameraFlashcardScreen> createState() => _CameraFlashcardScreenState();
}

class _CameraFlashcardScreenState extends State<CameraFlashcardScreen> {
  // Services and Authentication
  late FirebaseAuth _auth;
  late FluxService _fluxService;
  
  // UI State
  List<SignLanguageQuiz> _quizzes = [];
  int _currentQuizIndex = 0;
  int _correctCount = 0;
  int _totalAttempts = 0;
  bool _isLoading = true;
  bool _showResult = false;
  bool _answered = false;
  
  // Quiz State
  String? _selectedAnswer;
  late Stopwatch _timer;
  String? _selectedDifficulty;
  String? _selectedLanguage;

  // Constants
  static const String _fluxApiKey = 'bfl_WhqvUgLSsmY3CWmNEhbXSqhyaL4GTEBk';
  static const int _quizzesPerSession = 5;

  @override
  void initState() {
    super.initState();
    _auth = FirebaseAuth.instance;
    _selectedDifficulty = widget.difficulty ?? 'easy';
    _selectedLanguage = widget.language ?? 'ASL';
    _timer = Stopwatch();

    if (_selectedDifficulty == null || _selectedLanguage == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showDifficultyAndLanguageDialog();
      });
    } else {
      _initializeApp();
    }
  }

  void _initializeApp() async {
    try {
      // Initialize Flux Service with API key
      _fluxService = FluxService(apiKey: _fluxApiKey);
      
      // Generate initial quizzes
      await _generateQuizzes();
    } catch (e) {
      debugPrint('Error initializing app: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  /// Generate multiple quizzes with Flux images
  Future<void> _generateQuizzes() async {
    if (!mounted) return;
    
    setState(() => _isLoading = true);

    try {
      final List<SignLanguageQuiz> generatedQuizzes = [];
      
      // Sample quiz data
      final sampleQuizzes = _getSampleQuizzes();
      
      for (int i = 0; i < _quizzesPerSession && i < sampleQuizzes.length; i++) {
        final quiz = sampleQuizzes[i];
        
        // Generate image with Flux based on the correct word
        final imagePrompt = FluxService.createSignPrompt(
          quiz.correctWord,
          _selectedLanguage!,
          _selectedDifficulty!,
        );
        
        String? imageUrl;
        try {
          imageUrl = await _fluxService.generateSignImage(imagePrompt);
          debugPrint('Generated image for "${quiz.correctWord}": $imageUrl');
        } catch (e) {
          debugPrint('Failed to generate image for "${quiz.correctWord}": $e');
          // Continue without image if generation fails
        }
        
        // Add unique ID to quiz
        final quizWithId = SignLanguageQuiz(
          id: '${DateTime.now().millisecondsSinceEpoch}_$i',
          signDescription: quiz.signDescription,
          correctWord: quiz.correctWord,
          choices: quiz.choices,
          difficulty: quiz.difficulty,
          language: quiz.language,
          imageUrl: imageUrl,
        );
        
        generatedQuizzes.add(quizWithId);
      }

      if (mounted) {
        setState(() {
          _quizzes = generatedQuizzes;
          _isLoading = false;
          _currentQuizIndex = 0;
          _correctCount = 0;
          _totalAttempts = 0;
        });
        
        debugPrint('Generated ${_quizzes.length} quizzes with images');
      }
    } catch (e) {
      debugPrint('Error generating quizzes: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generating quiz: $e')),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  /// Get sample quizzes based on difficulty and language
  List<SignLanguageQuiz> _getSampleQuizzes() {
    final difficulty = _selectedDifficulty ?? 'easy';
    
    if (difficulty == 'easy') {
      return [
        SignLanguageQuiz(
          id: 'q1',
          signDescription: 'Hand moving up and down',
          correctWord: 'Hello',
          choices: ['Hello', 'Goodbye', 'Thank you', 'Sorry'],
          difficulty: 'easy',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q2',
          signDescription: 'Hands together',
          correctWord: 'Thank you',
          choices: ['Thank you', 'Please', 'Yes', 'No'],
          difficulty: 'easy',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q3',
          signDescription: 'Hand waving',
          correctWord: 'Goodbye',
          choices: ['Goodbye', 'Hello', 'Wait', 'Come'],
          difficulty: 'easy',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q4',
          signDescription: 'Head shaking',
          correctWord: 'No',
          choices: ['No', 'Yes', 'Maybe', 'Never'],
          difficulty: 'easy',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q5',
          signDescription: 'Head nodding',
          correctWord: 'Yes',
          choices: ['Yes', 'No', 'Okay', 'Sure'],
          difficulty: 'easy',
          language: _selectedLanguage!,
        ),
      ];
    } else if (difficulty == 'medium') {
      return [
        SignLanguageQuiz(
          id: 'q1',
          signDescription: 'Fingers spelling',
          correctWord: 'Water',
          choices: ['Water', 'Coffee', 'Milk', 'Juice'],
          difficulty: 'medium',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q2',
          signDescription: 'Pointing motion',
          correctWord: 'Doctor',
          choices: ['Doctor', 'Teacher', 'Engineer', 'Nurse'],
          difficulty: 'medium',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q3',
          signDescription: 'Circular hand movement',
          correctWord: 'Circle',
          choices: ['Circle', 'Square', 'Triangle', 'Line'],
          difficulty: 'medium',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q4',
          signDescription: 'Open hand to face',
          correctWord: 'Surprised',
          choices: ['Surprised', 'Happy', 'Sad', 'Angry'],
          difficulty: 'medium',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q5',
          signDescription: 'Hands on chest',
          correctWord: 'Love',
          choices: ['Love', 'Heart', 'Care', 'Friend'],
          difficulty: 'medium',
          language: _selectedLanguage!,
        ),
      ];
    } else {
      return [
        SignLanguageQuiz(
          id: 'q1',
          signDescription: 'Complex finger spelling sequence',
          correctWord: 'Beautiful',
          choices: ['Beautiful', 'Wonderful', 'Amazing', 'Excellent'],
          difficulty: 'hard',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q2',
          signDescription: 'Rapid hand movements',
          correctWord: 'Celebrate',
          choices: ['Celebrate', 'Party', 'Dance', 'Jump'],
          difficulty: 'hard',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q3',
          signDescription: 'Facial expression with hand sign',
          correctWord: 'Frustrated',
          choices: ['Frustrated', 'Annoyed', 'Tired', 'Bored'],
          difficulty: 'hard',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q4',
          signDescription: 'Two-handed complex gesture',
          correctWord: 'Understand',
          choices: ['Understand', 'Know', 'Learn', 'Study'],
          difficulty: 'hard',
          language: _selectedLanguage!,
        ),
        SignLanguageQuiz(
          id: 'q5',
          signDescription: 'Sequential hand positions',
          correctWord: 'Yesterday',
          choices: ['Yesterday', 'Today', 'Tomorrow', 'Always'],
          difficulty: 'hard',
          language: _selectedLanguage!,
        ),
      ];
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
                  const SizedBox(height: 16),
                  Text(
                    'Level: $_selectedDifficulty | Language: $_selectedLanguage',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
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
      _currentQuizIndex = 0;
      _correctCount = 0;
      _totalAttempts = 0;
      _showResult = false;
      _selectedAnswer = null;
      _answered = false;
    });
    _timer.reset();
    _generateQuizzes();
  }

  /// Handle user selecting an answer
  void _selectAnswer(String choice) async {
    if (_answered) return;

    setState(() {
      _selectedAnswer = choice;
      _answered = true;
      _showResult = true;
      _totalAttempts++;
    });

    final currentQuiz = _quizzes[_currentQuizIndex];
    final isCorrect = choice == currentQuiz.correctWord;

    if (isCorrect) {
      setState(() => _correctCount++);
    }

    // Save result to Firestore
    await _saveQuizResult(currentQuiz, choice, isCorrect);

    // Show result for 2 seconds before moving to next
    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      _nextQuiz();
    }
  }

  /// Save quiz result to Firestore
  Future<void> _saveQuizResult(
    SignLanguageQuiz quiz,
    String userAnswer,
    bool isCorrect,
  ) async {
    try {
      final userId = _auth.currentUser?.uid ?? 'anonymous';
      
      debugPrint('Quiz Result - User: $userId, Word: ${quiz.correctWord}, '
          'Answer: $userAnswer, Correct: $isCorrect');
      
      // Create result object
      final result = SignLanguageQuizResult(
        id: '${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        quizId: quiz.id,
        correctWord: quiz.correctWord,
        userAnswer: userAnswer,
        difficulty: quiz.difficulty,
        language: quiz.language,
        isCorrect: isCorrect,
        timeSpent: _timer.elapsedMilliseconds,
        completedAt: DateTime.now(),
      );
      
      // Save to Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('quiz_results')
          .doc(result.id)
          .set(result.toMap());
      
      debugPrint('Quiz result saved to Firestore: ${result.id}');
    } catch (e) {
      debugPrint('Error saving quiz result: $e');
    }
  }

  /// Move to next quiz
  void _nextQuiz() {
    setState(() {
      _showResult = false;
      _selectedAnswer = null;
      _answered = false;
    });

    if (_currentQuizIndex < _quizzes.length - 1) {
      setState(() => _currentQuizIndex++);
      _timer.reset();
      _timer.start();
    } else {
      _showSessionCompleteDialog();
    }
  }

  @override
  void dispose() {
    _timer.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedDifficulty == null || _selectedLanguage == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Sign Language Quiz'),
          backgroundColor: const Color(0xFF00782B),
        ),
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00782B)),
          ),
        ),
      );
    }

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Loading Quizzes...'),
          backgroundColor: const Color(0xFF00782B),
        ),
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00782B)),
          ),
        ),
      );
    }

    if (_quizzes.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('No Quizzes Available'),
          backgroundColor: const Color(0xFF00782B),
        ),
        body: const Center(
          child: Text('Failed to generate quizzes. Please try again.'),
        ),
      );
    }

    final currentQuiz = _quizzes[_currentQuizIndex];
    final progress = (_currentQuizIndex + 1) / _quizzes.length;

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
        appBar: AppBar(
          title: const Text('Sign Language Quiz'),
          backgroundColor: const Color(0xFF00782B),
          elevation: 0,
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Progress Bar
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Question ${_currentQuizIndex + 1}/$_quizzesPerSession',
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          '$_correctCount correct',
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF00782B)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: Colors.grey[300],
                        valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF00782B)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // Difficulty and Language badges
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _badgeWidget('Difficulty: $_selectedDifficulty',
                        _getDifficultyColor()),
                    const SizedBox(width: 12),
                    _badgeWidget('Language: $_selectedLanguage',
                        const Color(0xFF1976D2)),
                  ],
                ),
                const SizedBox(height: 24),

                // Sign Image or Description
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.withOpacity(0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Watch this sign:',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: Colors.grey[300] ?? Colors.grey),
                        ),
                        child: currentQuiz.imageUrl != null
                            ? Image.network(
                                currentQuiz.imageUrl!,
                                height: 300,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildFallbackText(currentQuiz.signDescription),
                                loadingBuilder: (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return SizedBox(
                                    height: 300,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        value: loadingProgress.expectedTotalBytes !=
                                                null
                                            ? loadingProgress
                                                    .cumulativeBytesLoaded /
                                                loadingProgress.expectedTotalBytes!
                                            : null,
                                      ),
                                    ),
                                  );
                                },
                              )
                            : _buildFallbackText(currentQuiz.signDescription),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Multiple Choice Options
                Text(
                  'What is this sign?',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 16),
                ...List.generate(
                  currentQuiz.choices.length,
                  (index) => _buildChoiceButton(
                    choice: currentQuiz.choices[index],
                    isSelected: _selectedAnswer == currentQuiz.choices[index],
                    isCorrect:
                        currentQuiz.choices[index] == currentQuiz.correctWord,
                    showResult: _showResult,
                    onTap: () => _selectAnswer(currentQuiz.choices[index]),
                  ),
                ),
                const SizedBox(height: 24),

                // Result Message
                if (_showResult)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _selectedAnswer == currentQuiz.correctWord
                          ? Colors.green.withOpacity(0.1)
                          : Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _selectedAnswer == currentQuiz.correctWord
                            ? Colors.green
                            : Colors.red,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          _selectedAnswer == currentQuiz.correctWord
                              ? '✅ Correct!'
                              : '❌ Incorrect',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _selectedAnswer == currentQuiz.correctWord
                                ? Colors.green[700]
                                : Colors.red[700],
                          ),
                        ),
                        const Spacer(),
                        if (_selectedAnswer != currentQuiz.correctWord)
                          Text(
                            'The answer is: ${currentQuiz.correctWord}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.red[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Build fallback text widget when image is not available
  Widget _buildFallbackText(String description) {
    return Text(
      description,
      style: const TextStyle(
        fontSize: 14,
        height: 1.6,
        color: Colors.black87,
      ),
    );
  }

  /// Build choice button widget
  Widget _buildChoiceButton({
    required String choice,
    required bool isSelected,
    required bool isCorrect,
    required bool showResult,
    required VoidCallback onTap,
  }) {
    Color backgroundColor = Colors.grey[100] ?? Colors.grey;
    Color borderColor = Colors.grey[300] ?? Colors.grey;
    Color textColor = Colors.black87;

    if (showResult) {
      if (isCorrect) {
        backgroundColor = Colors.green.withOpacity(0.2);
        borderColor = Colors.green;
        textColor = Colors.green[800] ?? Colors.green;
      } else if (isSelected) {
        backgroundColor = Colors.red.withOpacity(0.2);
        borderColor = Colors.red;
        textColor = Colors.red[800] ?? Colors.red;
      }
    } else if (isSelected) {
      backgroundColor = const Color(0xFF00782B).withOpacity(0.2);
      borderColor = const Color(0xFF00782B);
      textColor = const Color(0xFF00782B);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _answered ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: backgroundColor,
              border: Border.all(color: borderColor, width: 2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: textColor, width: 2),
                    color: isSelected && !showResult
                        ? textColor
                        : Colors.transparent,
                  ),
                  child: isSelected && !showResult
                      ? const Center(
                          child: Icon(Icons.check,
                              size: 16, color: Colors.white),
                        )
                      : const SizedBox(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    choice,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                ),
                if (showResult && isCorrect)
                  const Icon(Icons.check_circle, color: Colors.green, size: 24),
                if (showResult && isSelected && !isCorrect)
                  const Icon(Icons.cancel, color: Colors.red, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Badge widget for difficulty and language
  Widget _badgeWidget(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  /// Get difficulty color
  Color _getDifficultyColor() {
    switch (_selectedDifficulty) {
      case 'easy':
        return Colors.green;
      case 'medium':
        return Colors.orange;
      case 'hard':
        return Colors.red;
      default:
        return const Color(0xFF00782B);
    }
  }

  /// Show difficulty and language selection dialog
  void _showDifficultyAndLanguageDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Select Difficulty & Language'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Difficulty Selection
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Difficulty:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _difficultyButton('Easy', 'easy', ctx),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _difficultyButton('Medium', 'medium', ctx),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _difficultyButton('Hard', 'hard', ctx),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Language Selection
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Language:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _languageButton('ASL', 'ASL', ctx),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _languageButton('FSL', 'FSL', ctx),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Difficulty selection button
  Widget _difficultyButton(String title, String difficulty, BuildContext ctx) {
    return ElevatedButton(
      onPressed: () {
        setState(() => _selectedDifficulty = difficulty);
        if (_selectedLanguage != null) {
          Navigator.pop(ctx);
          _initializeApp();
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: _selectedDifficulty == difficulty
            ? const Color(0xFF00782B)
            : Colors.grey[300],
        foregroundColor: _selectedDifficulty == difficulty
            ? Colors.white
            : Colors.black,
      ),
      child: Text(title),
    );
  }

  /// Language selection button
  Widget _languageButton(String title, String language, BuildContext ctx) {
    return ElevatedButton(
      onPressed: () {
        setState(() => _selectedLanguage = language);
        if (_selectedDifficulty != null) {
          Navigator.pop(ctx);
          _initializeApp();
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: _selectedLanguage == language
            ? const Color(0xFF00782B)
            : Colors.grey[300],
        foregroundColor: _selectedLanguage == language
            ? Colors.white
            : Colors.black,
      ),
      child: Text(title),
    );
  }
}


