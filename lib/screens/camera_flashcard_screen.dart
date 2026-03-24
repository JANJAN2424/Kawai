import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:kamai/models/flashcard_models.dart';
import 'dart:async';

enum _FlashcardCategory { letter, number }

class _FlashcardAssetItem {
  final String id;
  final String answer;
  final String assetPath;
  final _FlashcardCategory category;

  const _FlashcardAssetItem({
    required this.id,
    required this.answer,
    required this.assetPath,
    required this.category,
  });

  String get questionText {
    return category == _FlashcardCategory.letter
        ? 'Which letter is shown?'
        : 'Which number is shown?';
  }
}

class _FlashcardQuiz {
  final String id;
  final String assetId;
  final String questionText;
  final String correctWord;
  final List<String> choices;
  final String difficulty;
  final String language;
  final String mediaAssetPath;

  const _FlashcardQuiz({
    required this.id,
    required this.assetId,
    required this.questionText,
    required this.correctWord,
    required this.choices,
    required this.difficulty,
    required this.language,
    required this.mediaAssetPath,
  });
}

class _DifficultyConfig {
  final int letterStartIndex;
  final int letterEndExclusive;
  final int numberStart;
  final int numberEndInclusive;
  final int choiceCount;

  const _DifficultyConfig({
    required this.letterStartIndex,
    required this.letterEndExclusive,
    required this.numberStart,
    required this.numberEndInclusive,
    required this.choiceCount,
  });
}

class _LeaderboardEntry {
  final String userId;
  final String displayName;
  final int correctCount;
  final int attemptCount;
  final DateTime? lastPlayedAt;

  const _LeaderboardEntry({
    required this.userId,
    required this.displayName,
    required this.correctCount,
    required this.attemptCount,
    required this.lastPlayedAt,
  });

  double get accuracy => attemptCount == 0 ? 0.0 : correctCount / attemptCount;
}

class _LeaderboardAccumulator {
  int correctCount = 0;
  int attemptCount = 0;
  DateTime? lastPlayedAt;

  double get accuracy => attemptCount == 0 ? 0.0 : correctCount / attemptCount;
}

class CameraFlashcardScreen extends StatefulWidget {
  final String? language; // 'ASL' or 'FSL'

  const CameraFlashcardScreen({super.key, this.language});

  @override
  State<CameraFlashcardScreen> createState() => _CameraFlashcardScreenState();
}

class _CameraFlashcardScreenState extends State<CameraFlashcardScreen> {
  // Services and Authentication
  late FirebaseAuth _auth;
  final math.Random _random = math.Random();

  // UI State
  List<_FlashcardQuiz> _quizzes = [];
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
  String? _lastQuizAssetId;
  late final String _sessionUserId;
  Timer? _transitionTimer;
  int _secondsUntilNextQuestion = 0;
  static const int _secondsBetweenQuestions = 5;
  static const int _quizzesPerSession = 5;

  @override
  void initState() {
    super.initState();
    _auth = FirebaseAuth.instance;
    _sessionUserId =
        _auth.currentUser?.uid ??
        'guest_${DateTime.now().millisecondsSinceEpoch}';
    _selectedLanguage = widget.language ?? 'ASL';
    _timer = Stopwatch();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _showDifficultySelectionDialog();
      }
    });
  }

  Future<void> _initializeApp() async {
    try {
      // Generate initial quizzes
      await _generateQuizzes();
    } catch (e) {
      debugPrint('Error initializing app: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  /// Generate multiple quizzes from local GIF assets.
  Future<void> _generateQuizzes() async {
    if (!mounted) return;

    _transitionTimer?.cancel();

    setState(() {
      _isLoading = true;
      _showResult = false;
      _selectedAnswer = null;
      _answered = false;
      _secondsUntilNextQuestion = 0;
    });

    try {
      final generatedQuizzes = _buildRandomQuizzes();

      if (mounted) {
        setState(() {
          _quizzes = generatedQuizzes;
          _isLoading = false;
          _currentQuizIndex = 0;
          _correctCount = 0;
          _totalAttempts = 0;
        });

        _timer
          ..reset()
          ..start();

        debugPrint('Generated ${_quizzes.length} local asset quizzes.');
      }
    } catch (e) {
      debugPrint('Error generating quizzes: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error generating quiz: $e')));
        setState(() => _isLoading = false);
      }
    }
  }

  _DifficultyConfig _difficultyConfig(String difficulty) {
    switch (difficulty) {
      case 'easy':
        return const _DifficultyConfig(
          letterStartIndex: 0,
          letterEndExclusive: 8,
          numberStart: 1,
          numberEndInclusive: 4,
          choiceCount: 4,
        );
      case 'medium':
        return const _DifficultyConfig(
          letterStartIndex: 8,
          letterEndExclusive: 18,
          numberStart: 5,
          numberEndInclusive: 7,
          choiceCount: 4,
        );
      case 'hard':
        return const _DifficultyConfig(
          letterStartIndex: 18,
          letterEndExclusive: 26,
          numberStart: 8,
          numberEndInclusive: 10,
          choiceCount: 5,
        );
      default:
        return const _DifficultyConfig(
          letterStartIndex: 0,
          letterEndExclusive: 26,
          numberStart: 1,
          numberEndInclusive: 10,
          choiceCount: 4,
        );
    }
  }

  String _fallbackDisplayName(String userId) {
    if (userId.startsWith('guest_') || userId == 'anonymous') {
      return 'You';
    }
    if (userId.length <= 8) {
      return 'User';
    }
    return 'User ${userId.substring(0, 8)}';
  }

  String _currentPlayerDisplayName() {
    final currentUser = _auth.currentUser;
    final displayName = currentUser?.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }

    final email = currentUser?.email?.trim();
    if (email != null && email.isNotEmpty) {
      return email.split('@').first;
    }

    return _fallbackDisplayName(_sessionUserId);
  }

  List<_FlashcardAssetItem> _buildLetterItems(
    int startIndex,
    int endExclusive,
  ) {
    return List<_FlashcardAssetItem>.generate(endExclusive - startIndex, (
      offset,
    ) {
      final index = startIndex + offset;
      final letter = String.fromCharCode(65 + index);
      return _FlashcardAssetItem(
        id: 'letter_$letter',
        answer: letter,
        assetPath: 'lib/learnscreens/Letters/videos/$letter.gif',
        category: _FlashcardCategory.letter,
      );
    });
  }

  List<_FlashcardAssetItem> _buildNumberItems(
    int startNumber,
    int endNumberInclusive,
  ) {
    return List<_FlashcardAssetItem>.generate(
      endNumberInclusive - startNumber + 1,
      (offset) {
        final number = startNumber + offset;
        return _FlashcardAssetItem(
          id: 'number_$number',
          answer: '$number',
          assetPath: 'lib/learnscreens/numbers/videos/$number.gif',
          category: _FlashcardCategory.number,
        );
      },
    );
  }

  List<_FlashcardAssetItem> _buildAvailableAssetItems(String difficulty) {
    final config = _difficultyConfig(difficulty);
    return [
      ..._buildLetterItems(config.letterStartIndex, config.letterEndExclusive),
      ..._buildNumberItems(config.numberStart, config.numberEndInclusive),
    ];
  }

  List<_FlashcardAssetItem> _buildAllAssetItems() {
    return [..._buildLetterItems(0, 26), ..._buildNumberItems(1, 10)];
  }

  List<String> _buildChoices(
    _FlashcardAssetItem item,
    List<_FlashcardAssetItem> pool,
    int totalChoices,
  ) {
    final desiredChoiceCount = math.max(totalChoices, 4);
    final desiredDistractors = desiredChoiceCount - 1;

    final preferredCandidates =
        pool
            .where(
              (candidate) =>
                  candidate.category == item.category &&
                  candidate.id != item.id,
            )
            .toList()
          ..shuffle(_random);

    final fallbackCandidates =
        pool
            .where(
              (candidate) =>
                  candidate.category != item.category &&
                  candidate.id != item.id,
            )
            .toList()
          ..shuffle(_random);

    final distractorAnswers = <String>[];
    for (final candidate in [...preferredCandidates, ...fallbackCandidates]) {
      if (distractorAnswers.length >= desiredDistractors) {
        break;
      }
      if (!distractorAnswers.contains(candidate.answer)) {
        distractorAnswers.add(candidate.answer);
      }
    }

    final choices = [...distractorAnswers, item.answer]..shuffle(_random);
    return choices;
  }

  List<_FlashcardQuiz> _buildRandomQuizzes() {
    final difficulty = _selectedDifficulty ?? 'medium';
    final config = _difficultyConfig(difficulty);
    final availableItems = _buildAvailableAssetItems(difficulty);
    final fullPool = _buildAllAssetItems();
    availableItems.shuffle(_random);

    if (_lastQuizAssetId != null &&
        availableItems.length > 1 &&
        availableItems.first.id == _lastQuizAssetId) {
      final swapIndex = availableItems.indexWhere(
        (item) => item.id != _lastQuizAssetId,
      );
      if (swapIndex > 0) {
        final temp = availableItems[0];
        availableItems[0] = availableItems[swapIndex];
        availableItems[swapIndex] = temp;
      }
    }

    final quizCount = _quizzesPerSession < availableItems.length
        ? _quizzesPerSession
        : availableItems.length;

    final selectedItems = availableItems.take(quizCount).toList();
    final now = DateTime.now().millisecondsSinceEpoch;

    return selectedItems.map((item) {
      return _FlashcardQuiz(
        id: '${now}_${item.id}',
        assetId: item.id,
        questionText: item.questionText,
        correctWord: item.answer,
        choices: _buildChoices(item, fullPool, config.choiceCount),
        difficulty: difficulty,
        language: _selectedLanguage ?? 'ASL',
        mediaAssetPath: item.assetPath,
      );
    }).toList();
  }

  void _openSessionSummaryScreen() {
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => QuizSessionSummaryScreen(
          correctCount: _correctCount,
          totalAttempts: _totalAttempts,
          totalQuestions: _quizzes.length,
          difficulty: _selectedDifficulty ?? 'medium',
          language: _selectedLanguage ?? 'ASL',
          sessionUserId: _sessionUserId,
          sessionUserDisplayName: _currentPlayerDisplayName(),
        ),
      ),
    );
  }

  void _resetSession() {
    _transitionTimer?.cancel();
    setState(() {
      _currentQuizIndex = 0;
      _correctCount = 0;
      _totalAttempts = 0;
      _showResult = false;
      _selectedAnswer = null;
      _answered = false;
      _secondsUntilNextQuestion = 0;
    });
    _timer.reset();
    _generateQuizzes();
  }

  /// Handle user selecting an answer
  void _selectAnswer(String choice) async {
    if (_answered) return;

    _transitionTimer?.cancel();

    setState(() {
      _selectedAnswer = choice;
      _answered = true;
      _showResult = true;
      _totalAttempts++;
      _secondsUntilNextQuestion = _secondsBetweenQuestions;
    });

    final currentQuiz = _quizzes[_currentQuizIndex];
    final isCorrect = choice == currentQuiz.correctWord;

    if (isCorrect) {
      setState(() => _correctCount++);
    }

    // Save result to Firestore
    await _saveQuizResult(currentQuiz, choice, isCorrect);

    _transitionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_secondsUntilNextQuestion <= 1) {
        timer.cancel();
        setState(() => _secondsUntilNextQuestion = 0);
        _nextQuiz();
        return;
      }

      setState(() {
        _secondsUntilNextQuestion--;
      });
    });
  }

  /// Save quiz result to Firestore
  Future<void> _saveQuizResult(
    _FlashcardQuiz quiz,
    String userAnswer,
    bool isCorrect,
  ) async {
    try {
      final userId = _sessionUserId;

      debugPrint(
        'Quiz Result - User: $userId, Word: ${quiz.correctWord}, '
        'Answer: $userAnswer, Correct: $isCorrect',
      );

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
    final currentQuiz = _quizzes[_currentQuizIndex];

    setState(() {
      _showResult = false;
      _selectedAnswer = null;
      _answered = false;
      _secondsUntilNextQuestion = 0;
    });

    if (_currentQuizIndex < _quizzes.length - 1) {
      _transitionTimer?.cancel();
      _lastQuizAssetId = currentQuiz.assetId;
      setState(() => _currentQuizIndex++);
      _timer.reset();
      _timer.start();
    } else {
      _transitionTimer?.cancel();
      _lastQuizAssetId = currentQuiz.assetId;
      _openSessionSummaryScreen();
    }
  }

  @override
  void dispose() {
    _transitionTimer?.cancel();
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
                const SizedBox(height: 24),
                Center(
                  child: _badgeWidget(
                    'Language: $_selectedLanguage',
                    const Color(0xFF1976D2),
                  ),
                ),
                const SizedBox(height: 24),

                // Quiz question and local media asset
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.withOpacity(0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Align(
                        alignment: Alignment.center,
                        child: Text(
                          currentQuiz.questionText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.grey[300] ?? Colors.grey,
                          ),
                        ),
                        child: SizedBox(
                          height: 300,
                          child: Center(
                            child: Image.asset(
                              currentQuiz.mediaAssetPath,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  _buildFallbackText(currentQuiz.questionText),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Multiple Choice Options
                Text(
                  'Choose the correct answer',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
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
                              ? 'Correct!'
                              : 'Incorrect',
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
                if (_showResult) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00782B).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF00782B).withOpacity(0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.timer, color: Color(0xFF00782B)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Next question in $_secondsUntilNextQuestion seconds',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
      style: const TextStyle(fontSize: 14, height: 1.6, color: Colors.black87),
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
                          child: Icon(
                            Icons.check,
                            size: 16,
                            color: Colors.white,
                          ),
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

  /// Show the start-of-quiz difficulty selection dialog
  void _showDifficultySelectionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Choose Difficulty'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pick a level to start the quiz.',
                style: TextStyle(fontSize: 13, color: Colors.grey[700]),
              ),
              const SizedBox(height: 16),
              _difficultyButton('Easy', 'easy', ctx),
              const SizedBox(height: 10),
              _difficultyButton('Medium', 'medium', ctx),
              const SizedBox(height: 10),
              _difficultyButton('Hard', 'hard', ctx),
            ],
          ),
        ),
      ),
    );
  }

  /// Difficulty selection button
  Widget _difficultyButton(String title, String difficulty, BuildContext ctx) {
    final isSelected = _selectedDifficulty == difficulty;

    return ElevatedButton(
      onPressed: () {
        setState(() => _selectedDifficulty = difficulty);
        Navigator.pop(ctx);
        _initializeApp();
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: isSelected
            ? const Color(0xFF00782B)
            : Colors.grey.shade200,
        foregroundColor: isSelected ? Colors.white : Colors.black87,
        elevation: isSelected ? 3 : 0,
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(
          color: isSelected ? const Color(0xFF00782B) : Colors.grey.shade400,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      child: Text(
        title,
        style: TextStyle(
          color: isSelected ? Colors.white : Colors.black87,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class QuizSessionSummaryScreen extends StatefulWidget {
  final int correctCount;
  final int totalAttempts;
  final int totalQuestions;
  final String difficulty;
  final String language;
  final String sessionUserId;
  final String sessionUserDisplayName;

  const QuizSessionSummaryScreen({
    super.key,
    required this.correctCount,
    required this.totalAttempts,
    required this.totalQuestions,
    required this.difficulty,
    required this.language,
    required this.sessionUserId,
    required this.sessionUserDisplayName,
  });

  @override
  State<QuizSessionSummaryScreen> createState() =>
      _QuizSessionSummaryScreenState();
}

class _QuizSessionSummaryScreenState extends State<QuizSessionSummaryScreen> {
  List<_LeaderboardEntry> _leaderboardEntries = [];
  bool _isLeaderboardLoading = true;
  int _leaderboardRequestId = 0;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard();
  }

  DateTime? _parseCompletedAt(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }

  String _resolveLeaderboardDisplayName(
    Map<String, dynamic>? data,
    String fallbackUserId,
  ) {
    final name = (data?['name'] as String?)?.trim();
    if (name != null && name.isNotEmpty) {
      return name;
    }

    final displayName = (data?['displayName'] as String?)?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }

    final username = (data?['username'] as String?)?.trim();
    if (username != null && username.isNotEmpty) {
      return username.startsWith('@') ? username : '@$username';
    }

    final email = (data?['email'] as String?)?.trim();
    if (email != null && email.isNotEmpty) {
      return email.split('@').first;
    }

    if (fallbackUserId == widget.sessionUserId) {
      return widget.sessionUserDisplayName;
    }

    return _fallbackDisplayName(fallbackUserId);
  }

  String _fallbackDisplayName(String userId) {
    if (userId.startsWith('guest_') || userId == 'anonymous') {
      return 'You';
    }
    if (userId.length <= 8) {
      return 'User';
    }
    return 'User ${userId.substring(0, 8)}';
  }

  int _compareLeaderboardStats(
    _LeaderboardAccumulator left,
    _LeaderboardAccumulator right,
  ) {
    final correctCompare = right.correctCount.compareTo(left.correctCount);
    if (correctCompare != 0) {
      return correctCompare;
    }

    final accuracyCompare = right.accuracy.compareTo(left.accuracy);
    if (accuracyCompare != 0) {
      return accuracyCompare;
    }

    final attemptCompare = right.attemptCount.compareTo(left.attemptCount);
    if (attemptCompare != 0) {
      return attemptCompare;
    }

    final leftTime =
        left.lastPlayedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final rightTime =
        right.lastPlayedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return rightTime.compareTo(leftTime);
  }

  _LeaderboardEntry _buildCurrentSessionEntry() {
    return _LeaderboardEntry(
      userId: widget.sessionUserId,
      displayName: widget.sessionUserDisplayName,
      correctCount: widget.correctCount,
      attemptCount: widget.totalAttempts,
      lastPlayedAt: DateTime.now(),
    );
  }

  Future<void> _loadLeaderboard() async {
    if (!mounted) return;

    final requestId = ++_leaderboardRequestId;

    setState(() {
      _isLeaderboardLoading = true;
    });

    try {
      final recentSnapshot = await FirebaseFirestore.instance
          .collectionGroup('quiz_results')
          .orderBy('completedAt', descending: true)
          .limit(500)
          .get();

      final statsByUser = <String, _LeaderboardAccumulator>{};

      for (final doc in recentSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>? ?? <String, dynamic>{};
        if (data['difficulty'] != widget.difficulty ||
            data['language'] != widget.language) {
          continue;
        }

        final userId = (data['userId'] as String?)?.trim() ?? '';
        if (userId.isEmpty) {
          continue;
        }

        final accumulator = statsByUser.putIfAbsent(
          userId,
          _LeaderboardAccumulator.new,
        );
        accumulator.attemptCount += 1;
        if (data['isCorrect'] == true) {
          accumulator.correctCount += 1;
        }

        final completedAt = _parseCompletedAt(data['completedAt']);
        if (completedAt != null &&
            (accumulator.lastPlayedAt == null ||
                completedAt.isAfter(accumulator.lastPlayedAt!))) {
          accumulator.lastPlayedAt = completedAt;
        }
      }

      final sortedUserIds = statsByUser.keys.toList()
        ..sort((left, right) {
          return _compareLeaderboardStats(
            statsByUser[left]!,
            statsByUser[right]!,
          );
        });

      final topUserIds = sortedUserIds.take(5).toList();
      final topUserDocs = await Future.wait(
        topUserIds.map((userId) {
          return FirebaseFirestore.instance
              .collection('users')
              .doc(userId)
              .get();
        }),
      );

      final nameByUserId = <String, String>{};
      for (final doc in topUserDocs) {
        if (!doc.exists) {
          continue;
        }

        nameByUserId[doc.id] = _resolveLeaderboardDisplayName(
          doc.data(),
          doc.id,
        );
      }

      final entries = topUserIds.map((userId) {
        final stats = statsByUser[userId]!;
        return _LeaderboardEntry(
          userId: userId,
          displayName: nameByUserId[userId] ?? _fallbackDisplayName(userId),
          correctCount: stats.correctCount,
          attemptCount: stats.attemptCount,
          lastPlayedAt: stats.lastPlayedAt,
        );
      }).toList();

      if (widget.totalAttempts > 0 &&
          !entries.any((entry) => entry.userId == widget.sessionUserId)) {
        entries.add(_buildCurrentSessionEntry());
      }

      if (entries.isEmpty && widget.totalAttempts > 0) {
        entries.add(_buildCurrentSessionEntry());
      }

      if (!mounted || requestId != _leaderboardRequestId) return;
      setState(() {
        _leaderboardEntries = entries;
      });
    } catch (e) {
      debugPrint('Error loading summary leaderboard: $e');
      if (mounted && requestId == _leaderboardRequestId) {
        setState(() {
          _leaderboardEntries = widget.totalAttempts > 0
              ? [_buildCurrentSessionEntry()]
              : <_LeaderboardEntry>[];
        });
      }
    } finally {
      if (mounted && requestId == _leaderboardRequestId) {
        setState(() {
          _isLeaderboardLoading = false;
        });
      }
    }
  }

  Widget _buildStatTile(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color.withOpacity(0.85),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardTile({
    required int rank,
    required _LeaderboardEntry entry,
    required bool isLast,
  }) {
    final isCurrentUser = entry.userId == widget.sessionUserId;
    final rankColor = rank == 1
        ? Colors.amber.shade700
        : rank == 2
        ? Colors.blueGrey
        : rank == 3
        ? Colors.deepOrange
        : const Color(0xFF00782B);

    return Container(
      margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? const Color(0xFF00782B).withOpacity(0.08)
            : Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrentUser ? const Color(0xFF00782B) : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: rankColor.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$rank',
                style: TextStyle(fontWeight: FontWeight.bold, color: rankColor),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    if (isCurrentUser)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00782B).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(0xFF00782B).withOpacity(0.2),
                          ),
                        ),
                        child: const Text(
                          'You',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF00782B),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${entry.correctCount} correct out of ${entry.attemptCount}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${(entry.accuracy * 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF00782B),
                ),
              ),
              Text(
                'accuracy',
                style: TextStyle(fontSize: 11, color: Colors.grey[600]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accuracy = widget.totalAttempts > 0
        ? ((widget.correctCount / widget.totalAttempts) * 100).toStringAsFixed(
            1,
          )
        : '0.0';
    final progress = 1.0;
    final leaderboardEntries = _leaderboardEntries.isNotEmpty
        ? _leaderboardEntries
        : (widget.totalAttempts > 0
              ? <_LeaderboardEntry>[_buildCurrentSessionEntry()]
              : <_LeaderboardEntry>[]);
    final wrongCount = math.max(widget.totalAttempts - widget.correctCount, 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Summary'),
        backgroundColor: const Color(0xFF00782B),
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF4FBF6), Colors.white],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF00782B).withOpacity(0.95),
                        const Color(0xFF0B8A36),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00782B).withOpacity(0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Session Complete',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.sessionUserDisplayName,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withOpacity(0.9),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          backgroundColor: Colors.white.withOpacity(0.25),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Progress',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '100% complete',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.95),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your Results',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _buildStatTile(
                            'Answered',
                            '${widget.totalAttempts}/${widget.totalQuestions}',
                            Colors.blue,
                          ),
                          _buildStatTile(
                            'Correct',
                            '${widget.correctCount}',
                            Colors.green,
                          ),
                          _buildStatTile('Wrong', '$wrongCount', Colors.red),
                          _buildStatTile(
                            'Accuracy',
                            '$accuracy%',
                            Colors.purple,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Level: ${widget.difficulty.toUpperCase()} | Language: ${widget.language}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.grey.shade200),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.emoji_events,
                            color: Colors.amber.shade700,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Leaderboard',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const Spacer(),
                          if (_isLeaderboardLoading)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF00782B),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Recent results for this quiz mode.',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 12),
                      if (leaderboardEntries.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Text(
                            _isLeaderboardLoading
                                ? 'Loading leaderboard...'
                                : 'No leaderboard data yet for this mode.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[700],
                            ),
                          ),
                        )
                      else
                        Column(
                          children: [
                            for (final entry
                                in leaderboardEntries.asMap().entries)
                              _buildLeaderboardTile(
                                rank: entry.key + 1,
                                entry: entry.value,
                                isLast:
                                    entry.key == leaderboardEntries.length - 1,
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => CameraFlashcardScreen(
                                language: widget.language,
                              ),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00782B),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Try Again',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(context).maybePop();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF00782B),
                          side: const BorderSide(color: Color(0xFF00782B)),
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Done',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
