import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kamai/models/fingerspelling_models.dart';
import 'package:kamai/services/firebase_service.dart';
import 'package:kamai/screens/fingerspelling_leaderboard.dart';
import 'package:kamai/screens/fingerspelling_progress.dart';
import 'dart:async';

class FingerspellingGameScreen extends StatefulWidget {
  const FingerspellingGameScreen({super.key});

  @override
  State<FingerspellingGameScreen> createState() =>
      _FingerspellingGameScreenState();
}

class _FingerspellingGameScreenState extends State<FingerspellingGameScreen>
    with TickerProviderStateMixin {
  final FirebaseService _firebaseService = FirebaseService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  late AnimationController _animationController;
  late AnimationController _feedbackAnimController;

  String _selectedDifficulty = 'medium';
  bool _isGameStarted = false;
  bool _isGameEnded = false;
  int _currentQuestionIndex = 0;
  int _score = 0;
  int _correctAnswers = 0;
  int _timeSpent = 0;
  String _userName = 'Player';
  late Timer _timer;

  final List<FingerspellingQuestion> _easyQuestions = [
    FingerspellingQuestion(
      id: '1',
      word: 'HELLO',
      options: ['HELLO', 'HELP', 'HELMET', 'HEAR'],
      correctAnswer: 0,
      difficulty: 'easy',
    ),
    FingerspellingQuestion(
      id: '2',
      word: 'THANK',
      options: ['THANK', 'THANKS', 'THINK', 'THING'],
      correctAnswer: 0,
      difficulty: 'easy',
    ),
    FingerspellingQuestion(
      id: '3',
      word: 'HAPPY',
      options: ['HAPPY', 'HAPPEN', 'HAD', 'HAND'],
      correctAnswer: 0,
      difficulty: 'easy',
    ),
    FingerspellingQuestion(
      id: '4',
      word: 'GOODBYE',
      options: ['GOODBYE', 'GOOD', 'GOD', 'GOOD-BYE'],
      correctAnswer: 0,
      difficulty: 'easy',
    ),
    FingerspellingQuestion(
      id: '5',
      word: 'PLEASE',
      options: ['PLEASE', 'PLAY', 'PLACE', 'PLANE'],
      correctAnswer: 0,
      difficulty: 'easy',
    ),
  ];

  final List<FingerspellingQuestion> _mediumQuestions = [
    FingerspellingQuestion(
      id: '6',
      word: 'FRIEND',
      options: ['FRIEND', 'FIRST', 'FOOD', 'FREE'],
      correctAnswer: 0,
      difficulty: 'medium',
    ),
    FingerspellingQuestion(
      id: '7',
      word: 'UNDERSTAND',
      options: ['UNDERSTAND', 'UNDER', 'STAND', 'STUDENT'],
      correctAnswer: 0,
      difficulty: 'medium',
    ),
    FingerspellingQuestion(
      id: '8',
      word: 'BEAUTIFUL',
      options: ['BEAUTIFUL', 'BEAUTY', 'BEAUTIFUL', 'BEAUTIFUL'],
      correctAnswer: 0,
      difficulty: 'medium',
    ),
    FingerspellingQuestion(
      id: '9',
      word: 'IMPORTANT',
      options: ['IMPORTANT', 'IMPORT', 'IMPORTANCE', 'IMPORTANT'],
      correctAnswer: 0,
      difficulty: 'medium',
    ),
    FingerspellingQuestion(
      id: '10',
      word: 'CELEBRATE',
      options: ['CELEBRATE', 'CELEBRATE', 'CELL', 'CELEBRATION'],
      correctAnswer: 0,
      difficulty: 'medium',
    ),
  ];

  final List<FingerspellingQuestion> _hardQuestions = [
    FingerspellingQuestion(
      id: '11',
      word: 'ACCOMPLISHMENT',
      options: ['ACCOMPLISHMENT', 'ACCOMPLISH', 'ACCOMPLICE', 'ACCOUNT'],
      correctAnswer: 0,
      difficulty: 'hard',
    ),
    FingerspellingQuestion(
      id: '12',
      word: 'COMMUNICATION',
      options: ['COMMUNICATION', 'COMMUNITY', 'COMMUNICATE', 'COMMON'],
      correctAnswer: 0,
      difficulty: 'hard',
    ),
    FingerspellingQuestion(
      id: '13',
      word: 'RESPONSIBLE',
      options: ['RESPONSIBLE', 'RESPONSE', 'RESPONSIBILITY', 'RESPOND'],
      correctAnswer: 0,
      difficulty: 'hard',
    ),
    FingerspellingQuestion(
      id: '14',
      word: 'INDEPENDENCE',
      options: ['INDEPENDENCE', 'INDEPENDENT', 'INDEPENDENT', 'INTERDEPENDENT'],
      correctAnswer: 0,
      difficulty: 'hard',
    ),
    FingerspellingQuestion(
      id: '15',
      word: 'PERSEVERANCE',
      options: ['PERSEVERANCE', 'PERSEVER', 'PERSEVERE', 'PRESERVE'],
      correctAnswer: 0,
      difficulty: 'hard',
    ),
  ];

  late List<FingerspellingQuestion> _currentQuestions;
  int? _selectedAnswerIndex;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _feedbackAnimController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _loadUserName();
  }

  void _loadUserName() async {
    final user = _auth.currentUser;
    if (user != null) {
      final firestore = FirebaseFirestore.instance;
      final doc = await firestore
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists && doc.data() != null) {
        setState(() {
          _userName = doc.data()!['name'] ?? 'Player';
        });
      }
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    _animationController.dispose();
    _feedbackAnimController.dispose();
    super.dispose();
  }

  void _startGame() {
    setState(() {
      _isGameStarted = true;
      _isGameEnded = false;
      _currentQuestionIndex = 0;
      _score = 0;
      _correctAnswers = 0;
      _timeSpent = 0;
      _selectedAnswerIndex = null;

      if (_selectedDifficulty == 'easy') {
        _currentQuestions = List.from(_easyQuestions);
      } else if (_selectedDifficulty == 'medium') {
        _currentQuestions = List.from(_mediumQuestions);
      } else {
        _currentQuestions = List.from(_hardQuestions);
      }
    });

    _animationController.forward();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _timeSpent++;
      });
    });
  }

  void _answerQuestion(int selectedIndex) {
    if (_selectedAnswerIndex != null) return;

    final question = _currentQuestions[_currentQuestionIndex];
    final isCorrect = selectedIndex == question.correctAnswer;

    setState(() {
      _selectedAnswerIndex = selectedIndex;
      if (isCorrect) {
        _correctAnswers++;
        int points = 10;
        if (_selectedDifficulty == 'medium') {
          points = 20;
        // ignore: curly_braces_in_flow_control_structures
        } else if (_selectedDifficulty == 'hard') points = 50;
        _score += points;
      }
    });

    _feedbackAnimController.forward().then((_) {
      Future.delayed(const Duration(seconds: 1), () {
        _nextQuestion();
      });
    });
  }

  void _nextQuestion() {
    if (_currentQuestionIndex < _currentQuestions.length - 1) {
      setState(() {
        _currentQuestionIndex++;
        _selectedAnswerIndex = null;
      });
      _animationController.reset();
      _animationController.forward();
      _feedbackAnimController.reset();
    } else {
      _endGame();
    }
  }

  void _endGame() {
    _timer.cancel();
    setState(() {
      _isGameEnded = true;
      _isGameStarted = false;
    });
    _saveGameScore();
  }

  void _saveGameScore() async {
    final user = _auth.currentUser;
    if (user != null) {
      await _firebaseService.saveGameScore(
        userName: _userName,
        score: _score,
        correctAnswers: _correctAnswers,
        totalQuestions: _currentQuestions.length,
        difficulty: _selectedDifficulty,
        timeSpent: _timeSpent,
      );

      await _firebaseService.saveUserProgress(
        userName: _userName,
        correctAnswers: _correctAnswers,
        totalQuestions: _currentQuestions.length,
        difficulty: _selectedDifficulty,
      );
    }
  }

  void _resetGame() {
    setState(() {
      _isGameStarted = false;
      _isGameEnded = false;
      _currentQuestionIndex = 0;
      _score = 0;
      _correctAnswers = 0;
      _timeSpent = 0;
      _selectedAnswerIndex = null;
    });
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (_isGameStarted) {
          final shouldExit = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text('Quit Game?'),
              content: const Text('Your progress will be lost.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00782B),
                  ),
                  child: const Text('Quit'),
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
            Positioned.fill(
              child: Image.asset(
                'assets/bg.png',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Container(color: Colors.grey[100]),
              ),
            ),
            Positioned.fill(
              child: Container(
                color: Colors.white.withOpacity(0.40),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: Color(0xFF00782B),
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const Expanded(
                          child: Center(
                            child: Text(
                              'Fingerspelling Game',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 26,
                          child: _isGameStarted
                              ? Text(
                                  _formatTime(_timeSpent),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _isGameEnded
                        ? _buildGameEndScreen()
                        : _isGameStarted
                            ? _buildGameScreen()
                            : _buildDifficultySelectionScreen(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDifficultySelectionScreen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          const Icon(
            Icons.back_hand_outlined,
            size: 60,
            color: Color(0xFF00782B),
          ),
          const SizedBox(height: 20),
          const Text(
            'Select Difficulty',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Color(0xFF00782B),
            ),
          ),
          const SizedBox(height: 30),
          _buildDifficultyCard('Easy', 'Perfect for beginners',
              const Color(0xFF4CAF50), 'easy', _easyQuestions.length),
          const SizedBox(height: 16),
          _buildDifficultyCard('Medium', 'Challenge yourself',
              const Color(0xFFFFC107), 'medium', _mediumQuestions.length),
          const SizedBox(height: 16),
          _buildDifficultyCard('Hard', 'Master the skill',
              const Color(0xFFE53935), 'hard', _hardQuestions.length),
          const SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _startGame,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start Game'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00782B),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildDifficultyCard(String title, String description,
      Color cardColor, String difficulty, int questions) {
    final isSelected = _selectedDifficulty == difficulty;
    return GestureDetector(
      onTap: () => setState(() => _selectedDifficulty = difficulty),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? cardColor : Colors.transparent,
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: cardColor.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: cardColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  title == 'Easy'
                      ? '⭐'
                      : title == 'Medium'
                          ? '⭐⭐'
                          : '⭐⭐⭐',
                  style: const TextStyle(fontSize: 24),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF00782B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$questions questions',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF00782B),
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cardColor,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(
                    Icons.check,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameScreen() {
    final question = _currentQuestions[_currentQuestionIndex];
    final progress = (_currentQuestionIndex + 1) / _currentQuestions.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Question ${_currentQuestionIndex + 1}/${_currentQuestions.length}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF00782B),
                ),
              ),
              Text(
                'Score: $_score',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF00782B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(
                _selectedDifficulty == 'easy'
                    ? const Color(0xFF4CAF50)
                    : _selectedDifficulty == 'medium'
                        ? const Color(0xFFFFC107)
                        : const Color(0xFFE53935),
              ),
            ),
          ),
          const SizedBox(height: 40),
          Text(
            'Spell this word:',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.95),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              question.word,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: Color(0xFF00782B),
                letterSpacing: 2,
              ),
            ),
          ),
          const SizedBox(height: 40),
          ...List.generate(
            question.options.length,
            (index) {
              final isSelected = _selectedAnswerIndex == index;
              final isCorrect = index == question.correctAnswer;

              Color? backgroundColor;
              Color? borderColor;

              if (_selectedAnswerIndex != null) {
                if (isSelected && isCorrect) {
                  backgroundColor = const Color(0xFF4CAF50).withOpacity(0.2);
                  borderColor = const Color(0xFF4CAF50);
                } else if (isSelected && !isCorrect) {
                  backgroundColor = const Color(0xFFE53935).withOpacity(0.2);
                  borderColor = const Color(0xFFE53935);
                } else if (isCorrect && !isSelected) {
                  backgroundColor = const Color(0xFF4CAF50).withOpacity(0.2);
                  borderColor = const Color(0xFF4CAF50);
                } else {
                  backgroundColor = Colors.grey[200];
                  borderColor = Colors.grey[400];
                }
              } else {
                backgroundColor = Colors.white.withOpacity(0.9);
                borderColor = const Color(0xFF00782B);
              }

              return GestureDetector(
                onTap: _selectedAnswerIndex == null
                    ? () => _answerQuestion(index)
                    : null,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor!, width: 2),
                  ),
                  child: Row(
                    children: [
                      if (_selectedAnswerIndex != null) ...[
                        if (isSelected && isCorrect)
                          const Icon(
                            Icons.check_circle,
                            color: Color(0xFF4CAF50),
                            size: 24,
                          )
                        else if (isSelected && !isCorrect)
                          const Icon(
                            Icons.cancel,
                            color: Color(0xFFE53935),
                            size: 24,
                          )
                        else if (isCorrect)
                          const Icon(
                            Icons.check_circle,
                            color: Color(0xFF4CAF50),
                            size: 24,
                          )
                        else
                          const SizedBox(width: 24),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Text(
                          question.options[index],
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: _selectedAnswerIndex != null
                                ? (isSelected && isCorrect
                                    ? const Color(0xFF4CAF50)
                                    : isSelected && !isCorrect
                                        ? const Color(0xFFE53935)
                                        : isCorrect
                                            ? const Color(0xFF4CAF50)
                                            : Colors.grey[600])
                                : const Color(0xFF00782B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildGameEndScreen() {
    final accuracy =
        (_correctAnswers / _currentQuestions.length * 100).toStringAsFixed(1);
    final totalQuestions = _currentQuestions.length;

    Color performanceColor;
    String performanceText;
    IconData performanceIcon;

    final accuracyValue = double.parse(accuracy);
    if (accuracyValue >= 80) {
      performanceColor = const Color(0xFF4CAF50);
      performanceText = 'Excellent!';
      performanceIcon = Icons.star;
    } else if (accuracyValue >= 60) {
      performanceColor = const Color(0xFFFFC107);
      performanceText = 'Good!';
      performanceIcon = Icons.thumb_up;
    } else {
      performanceColor = const Color(0xFFE53935);
      performanceText = 'Keep Practicing!';
      performanceIcon = Icons.flag;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 40),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: performanceColor.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                performanceIcon,
                size: 50,
                color: performanceColor,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            performanceText,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: performanceColor,
            ),
          ),
          const SizedBox(height: 30),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.95),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Column(
              children: [
                _buildStatRow('Final Score', _score.toString(),
                    const Color(0xFF00782B)),
                const Divider(height: 20),
                _buildStatRow('Correct Answers',
                    '$_correctAnswers / $totalQuestions', Colors.blue),
                const Divider(height: 20),
                _buildStatRow('Accuracy', '$accuracy%', performanceColor),
                const Divider(height: 20),
                _buildStatRow(
                    'Time Spent', _formatTime(_timeSpent), Colors.purple),
                const Divider(height: 20),
                _buildStatRow(
                    'Difficulty',
                    _selectedDifficulty.toUpperCase(),
                    _selectedDifficulty == 'easy'
                        ? const Color(0xFF4CAF50)
                        : _selectedDifficulty == 'medium'
                            ? const Color(0xFFFFC107)
                            : const Color(0xFFE53935)),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const FingerspellingProgressScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.trending_up),
                  label: const Text('View Progress'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2B8A8A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const FingerspellingLeaderboardScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.leaderboard),
                  label: const Text('Leaderboard'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00782B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _resetGame(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Play Again'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00782B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            color: Colors.grey,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
