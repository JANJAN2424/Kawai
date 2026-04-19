import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kamai/models/flashcard_models.dart';
import 'package:kamai/theme/kawai_theme.dart';

const Color _brandPrimary = KawAIColors.deepTeal;
const Color _brandSecondary = KawAIColors.oceanTeal;
const Color _brandSuccess = KawAIColors.jade;
const Color _brandAccent = KawAIColors.gold;
const Color _brandAccentSoft = KawAIColors.softGold;
const Color _brandSurface = KawAIColors.cream;
const Color _brandSurfaceAlt = KawAIColors.mist;
const Color _brandSurfaceMuted = KawAIColors.mint;
const Color _brandText = KawAIColors.ink;
const Color _brandTextMuted = KawAIColors.mutedInk;

Color _leaderboardRankColor(int rank) {
  switch (rank) {
    case 1:
      return _brandAccent;
    case 2:
      return _brandSecondary;
    case 3:
      return _brandSuccess;
    default:
      return _brandPrimary;
  }
}

enum _FlashcardCategory { letter, number, wordPhrase }

const String _supplementalCategoryLabel = 'Colors, Days, Months & WH Questions';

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
    switch (category) {
      case _FlashcardCategory.letter:
        return 'Which letter is shown?';
      case _FlashcardCategory.number:
        return 'Which number is shown?';
      case _FlashcardCategory.wordPhrase:
        return 'Which sign is shown?';
    }
  }
}

class _SupplementalSignSpec {
  final String id;
  final String answer;
  final String assetPath;

  const _SupplementalSignSpec({
    required this.id,
    required this.answer,
    required this.assetPath,
  });
}

const List<_SupplementalSignSpec> _supplementalSignSpecs = [
  _SupplementalSignSpec(
    id: 'color_black',
    answer: 'Black',
    assetPath: 'lib/learnscreens/Colors/videos/BLACK.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_blue',
    answer: 'Blue',
    assetPath: 'lib/learnscreens/Colors/videos/BLUE.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_brown_variant_1',
    answer: 'Brown Variant 1',
    assetPath: 'lib/learnscreens/Colors/videos/BROWN VARIANT 1.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_brown_variant_2',
    answer: 'Brown Variant 2',
    assetPath: 'lib/learnscreens/Colors/videos/BROWN VARIANT 2.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_gold',
    answer: 'Gold',
    assetPath: 'lib/learnscreens/Colors/videos/GOLD.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_gray',
    answer: 'Gray',
    assetPath: 'lib/learnscreens/Colors/videos/GRAY.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_green',
    answer: 'Green',
    assetPath: 'lib/learnscreens/Colors/videos/GREEN.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_orange',
    answer: 'Orange',
    assetPath: 'lib/learnscreens/Colors/videos/ORANGE.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_pink',
    answer: 'Pink',
    assetPath: 'lib/learnscreens/Colors/videos/PINK.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_red',
    answer: 'Red',
    assetPath: 'lib/learnscreens/Colors/videos/RED.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_silver',
    answer: 'Silver',
    assetPath: 'lib/learnscreens/Colors/videos/SILVER.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_violet',
    answer: 'Violet',
    assetPath: 'lib/learnscreens/Colors/videos/VIOLET.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_white',
    answer: 'White',
    assetPath: 'lib/learnscreens/Colors/videos/WHITE.webp',
  ),
  _SupplementalSignSpec(
    id: 'color_yellow',
    answer: 'Yellow',
    assetPath: 'lib/learnscreens/Colors/videos/YELLOW.webp',
  ),
  _SupplementalSignSpec(
    id: 'day_monday',
    answer: 'Monday',
    assetPath: 'lib/learnscreens/Days/videos/MONDAY.webp',
  ),
  _SupplementalSignSpec(
    id: 'day_tuesday',
    answer: 'Tuesday',
    assetPath: 'lib/learnscreens/Days/videos/TUESDAY.webp',
  ),
  _SupplementalSignSpec(
    id: 'day_wednesday',
    answer: 'Wednesday',
    assetPath: 'lib/learnscreens/Days/videos/WEDNESDAY.webp',
  ),
  _SupplementalSignSpec(
    id: 'day_thursday',
    answer: 'Thursday',
    assetPath: 'lib/learnscreens/Days/videos/THURSDAY.webp',
  ),
  _SupplementalSignSpec(
    id: 'day_friday',
    answer: 'Friday',
    assetPath: 'lib/learnscreens/Days/videos/FRIDAY_.webp',
  ),
  _SupplementalSignSpec(
    id: 'day_saturday',
    answer: 'Saturday',
    assetPath: 'lib/learnscreens/Days/videos/SATURDAY.webp',
  ),
  _SupplementalSignSpec(
    id: 'day_sunday',
    answer: 'Sunday',
    assetPath: 'lib/learnscreens/Days/videos/SUNDAY.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_january',
    answer: 'January',
    assetPath: 'lib/learnscreens/Months/videos/JANUARY.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_february',
    answer: 'February',
    assetPath: 'lib/learnscreens/Months/videos/FEBRUARY.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_march',
    answer: 'March',
    assetPath: 'lib/learnscreens/Months/videos/MARCH.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_april',
    answer: 'April',
    assetPath: 'lib/learnscreens/Months/videos/APRIL.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_may',
    answer: 'May',
    assetPath: 'lib/learnscreens/Months/videos/MAY.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_june',
    answer: 'June',
    assetPath: 'lib/learnscreens/Months/videos/JUNE.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_july',
    answer: 'July',
    assetPath: 'lib/learnscreens/Months/videos/JULY.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_august',
    answer: 'August',
    assetPath: 'lib/learnscreens/Months/videos/AUGUST.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_september',
    answer: 'September',
    assetPath: 'lib/learnscreens/Months/videos/SEPTEMBER.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_october',
    answer: 'October',
    assetPath: 'lib/learnscreens/Months/videos/OCTOBER.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_november',
    answer: 'November',
    assetPath: 'lib/learnscreens/Months/videos/NOVEMBER.webp',
  ),
  _SupplementalSignSpec(
    id: 'month_december',
    answer: 'December',
    assetPath: 'lib/learnscreens/Months/videos/DECEMBER_.webp',
  ),
  _SupplementalSignSpec(
    id: 'wh_how',
    answer: 'How',
    assetPath: 'lib/learnscreens/WH_QUESTIONS/videos/HOW.webp',
  ),
  _SupplementalSignSpec(
    id: 'wh_what',
    answer: 'What',
    assetPath: 'lib/learnscreens/WH_QUESTIONS/videos/WHAT.webp',
  ),
  _SupplementalSignSpec(
    id: 'wh_when',
    answer: 'When',
    assetPath: 'lib/learnscreens/WH_QUESTIONS/videos/WHEN.webp',
  ),
  _SupplementalSignSpec(
    id: 'wh_where',
    answer: 'Where',
    assetPath: 'lib/learnscreens/WH_QUESTIONS/videos/WHERE_.webp',
  ),
  _SupplementalSignSpec(
    id: 'wh_which',
    answer: 'Which',
    assetPath: 'lib/learnscreens/WH_QUESTIONS/videos/WHICH.webp',
  ),
  _SupplementalSignSpec(
    id: 'wh_who',
    answer: 'Who',
    assetPath: 'lib/learnscreens/WH_QUESTIONS/videos/WHO.webp',
  ),
  _SupplementalSignSpec(
    id: 'wh_why',
    answer: 'Why',
    assetPath: 'lib/learnscreens/WH_QUESTIONS/videos/WHY.webp',
  ),
];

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
  final int supplementalCount;
  final int choiceCount;

  const _DifficultyConfig({
    required this.letterStartIndex,
    required this.letterEndExclusive,
    required this.numberStart,
    required this.numberEndInclusive,
    required this.supplementalCount,
    required this.choiceCount,
  });
}

class _LeaderboardEntry {
  final String userId;
  final String displayName;
  final String? photoUrl;
  final int correctCount;
  final int attemptCount;
  final DateTime? lastPlayedAt;

  const _LeaderboardEntry({
    required this.userId,
    required this.displayName,
    required this.photoUrl,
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

class _ProgressAreaStats {
  final String label;
  final int attempts;
  final int correctCount;

  const _ProgressAreaStats({
    required this.label,
    required this.attempts,
    required this.correctCount,
  });

  double get accuracy => attempts == 0 ? 0.0 : correctCount / attempts;

  int get wrongCount => math.max(attempts - correctCount, 0);
}

class _ProgressFocusItem {
  final String label;
  final int attempts;
  final int correctCount;

  const _ProgressFocusItem({
    required this.label,
    required this.attempts,
    required this.correctCount,
  });

  double get accuracy => attempts == 0 ? 0.0 : correctCount / attempts;

  int get missedCount => math.max(attempts - correctCount, 0);
}

class _ProgressPreviewData {
  final int totalAttempts;
  final int correctCount;
  final int wrongCount;
  final double accuracy;
  final double averageResponseSeconds;
  final _ProgressAreaStats letters;
  final _ProgressAreaStats numbers;
  final _ProgressAreaStats wordPhrases;
  final List<_ProgressFocusItem> weakItems;
  final List<String> recommendations;

  const _ProgressPreviewData({
    required this.totalAttempts,
    required this.correctCount,
    required this.wrongCount,
    required this.accuracy,
    required this.averageResponseSeconds,
    required this.letters,
    required this.numbers,
    required this.wordPhrases,
    required this.weakItems,
    required this.recommendations,
  });
}

class _QuizSessionHistoryEntry {
  final String sessionId;
  final String displayName;
  final String difficulty;
  final int correctCount;
  final int attemptCount;
  final int totalQuestions;
  final double averageResponseSeconds;
  final DateTime completedAt;

  const _QuizSessionHistoryEntry({
    required this.sessionId,
    required this.displayName,
    required this.difficulty,
    required this.correctCount,
    required this.attemptCount,
    required this.totalQuestions,
    required this.averageResponseSeconds,
    required this.completedAt,
  });

  double get accuracy => attemptCount == 0 ? 0.0 : correctCount / attemptCount;

  int get missedCount => math.max(attemptCount - correctCount, 0);
}

String? _resolveLeaderboardPhotoUrl(
  Map<String, dynamic>? data, {
  String? fallbackPhotoUrl,
}) {
  final candidates = [
    data?['photoURL'],
    data?['profileImageUrl'],
    data?['photoUrl'],
    data?['avatarUrl'],
  ];

  for (final candidate in candidates) {
    final value = (candidate as String?)?.trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
  }

  final fallback = fallbackPhotoUrl?.trim();
  if (fallback != null && fallback.isNotEmpty) {
    return fallback;
  }

  return null;
}

class _LeaderboardAvatar extends StatelessWidget {
  final String displayName;
  final String? photoUrl;
  final double size;
  final Color borderColor;

  const _LeaderboardAvatar({
    required this.displayName,
    required this.photoUrl,
    required this.size,
    required this.borderColor,
  });

  String _initials() {
    final cleaned = displayName.trim();
    if (cleaned.isEmpty) {
      return 'U';
    }

    final parts = cleaned
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return ('${parts[0][0]}${parts[1][0]}').toUpperCase();
    }

    return cleaned
        .substring(0, cleaned.length.clamp(0, 2).toInt())
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl != null && photoUrl!.trim().isNotEmpty;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor.withOpacity(0.25), width: 1.5),
      ),
      child: ClipOval(
        child: hasPhoto
            ? Image.network(
                photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return _buildFallback();
                },
              )
            : _buildFallback(),
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      color: borderColor.withOpacity(0.10),
      child: Center(
        child: Text(
          _initials(),
          style: TextStyle(
            fontSize: size * 0.32,
            fontWeight: FontWeight.w800,
            color: borderColor,
          ),
        ),
      ),
    );
  }
}

class CameraFlashcardScreen extends StatefulWidget {
  const CameraFlashcardScreen({super.key});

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
  String? _lastQuizAssetId;
  late final String _sessionUserId;
  late final String _quizSessionId;
  late final Stream<QuerySnapshot<Map<String, dynamic>>>
  _lobbyLeaderboardStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _recentSessionStream;
  late final AudioPlayer _countdownPlayer;
  late final AudioPlayer _feedbackPlayer;
  Timer? _countdownTimer;
  Timer? _revealTimer;
  int _countdownSecondsRemaining = 0;
  bool _isCountdownVisible = false;
  int _sessionTimeSpentMilliseconds = 0;
  static const String _countdownAudioAsset = 'sounds/countdown_5_seconds.mp3';
  static const String _correctAudioAsset = 'sounds/correct.mp3';
  static const String _wrongAudioAsset = 'sounds/wrong.mp3';
  static const int _countdownDurationSeconds = 5;
  static const int _quizzesPerSession = 10;
  static const int _recentSessionRetentionDays = 3;
  static const int _recentSessionQueryLimit = 60;
  static const int _lobbyTopScoreDisplayLimit = 20;
  static const int _lobbyLeaderboardQueryLimit = 50;
  static const int _recentSessionsVisibleItems = 3;
  static const int _topScoresVisibleItems = 5;
  static const Duration _firestoreWriteTimeout = Duration(seconds: 2);

  @override
  void initState() {
    super.initState();
    _auth = FirebaseAuth.instance;
    _sessionUserId =
        _auth.currentUser?.uid ??
        'guest_${DateTime.now().millisecondsSinceEpoch}';
    _quizSessionId =
        '${_sessionUserId}_${DateTime.now().microsecondsSinceEpoch}';
    _timer = Stopwatch();
    _countdownPlayer = AudioPlayer();
    _feedbackPlayer = AudioPlayer();
    unawaited(_countdownPlayer.setReleaseMode(ReleaseMode.stop));
    unawaited(_feedbackPlayer.setReleaseMode(ReleaseMode.stop));
    _lobbyLeaderboardStream = FirebaseFirestore.instance
        .collection('users')
        .orderBy('quizCorrectCount', descending: true)
        .limit(_lobbyLeaderboardQueryLimit)
        .snapshots();
    _recentSessionStream = FirebaseFirestore.instance
        .collection('users')
        .doc(_sessionUserId)
        .collection('quiz_sessions')
        .where(
          'completedAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(
            _recentSessionsCutoffDate(),
          ),
        )
        .orderBy('completedAt', descending: true)
        .limit(_recentSessionQueryLimit)
        .snapshots();
  }

  Future<void> _initializeApp() async {
    try {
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

  DateTime? _parseLeaderboardTimestamp(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }

  String _difficultyDisplayLabel(String difficulty) {
    switch (difficulty.toLowerCase()) {
      case 'easy':
        return 'Easy';
      case 'medium':
        return 'Medium';
      case 'hard':
        return 'Hard';
      default:
        return difficulty.isEmpty
            ? 'Quiz'
            : difficulty[0].toUpperCase() + difficulty.substring(1);
    }
  }

  Color _difficultyAccentColor(String difficulty) {
    switch (difficulty.toLowerCase()) {
      case 'easy':
        return _brandSuccess;
      case 'medium':
        return _brandAccent;
      case 'hard':
        return _brandSecondary;
      default:
        return _brandPrimary;
    }
  }

  String _formatHistoryDate(DateTime completedAt) {
    final now = DateTime.now();
    final completed = DateTime(
      completedAt.year,
      completedAt.month,
      completedAt.day,
    );
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    if (completed == today) {
      return 'Today';
    }
    if (completed == yesterday) {
      return 'Yesterday';
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthLabel = months[completedAt.month - 1];
    return '$monthLabel ${completedAt.day}, ${completedAt.year}';
  }

  DateTime _recentSessionsCutoffDate() {
    final now = DateTime.now();
    return now.subtract(const Duration(days: _recentSessionRetentionDays));
  }

  double _boundedScrollableListHeight({
    required int itemCount,
    required int maxVisibleItems,
    required double tileExtent,
    double separatorExtent = 0,
  }) {
    final visibleCount = math.max(1, math.min(itemCount, maxVisibleItems));
    return (visibleCount * tileExtent) +
        (math.max(visibleCount - 1, 0) * separatorExtent);
  }

  List<_QuizSessionHistoryEntry> _buildRecentSessionEntries(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final entries = <_QuizSessionHistoryEntry>[];
    final cutoffDate = _recentSessionsCutoffDate();

    for (final doc in docs) {
      final data = doc.data();
      final sessionId = (data['sessionId'] as String?)?.trim() ?? doc.id.trim();
      if (sessionId.isEmpty) {
        continue;
      }

      final attemptCount =
          (data['attemptCount'] as num?)?.toInt() ??
          (data['totalQuestions'] as num?)?.toInt() ??
          0;
      if (attemptCount == 0) {
        continue;
      }

      final correctCount = (data['correctCount'] as num?)?.toInt() ?? 0;
      final totalQuestions =
          (data['totalQuestions'] as num?)?.toInt() ?? attemptCount;
      final displayName =
          (data['displayName'] as String?)?.trim() ??
          _currentPlayerDisplayName();
      final difficulty = (data['difficulty'] as String?)?.trim() ?? 'medium';
      final averageResponseSeconds =
          (data['averageResponseSeconds'] as num?)?.toDouble() ?? 0.0;
      final completedAt =
          _parseLeaderboardTimestamp(
            data['completedAt'] ?? data['updatedAt'],
          ) ??
          DateTime.now();
      if (completedAt.isBefore(cutoffDate)) {
        continue;
      }

      entries.add(
        _QuizSessionHistoryEntry(
          sessionId: sessionId,
          displayName: displayName,
          difficulty: difficulty,
          correctCount: correctCount,
          attemptCount: attemptCount,
          totalQuestions: totalQuestions,
          averageResponseSeconds: averageResponseSeconds,
          completedAt: completedAt,
        ),
      );
    }

    entries.sort(
      (left, right) => right.completedAt.compareTo(left.completedAt),
    );
    return entries;
  }

  Future<void> _saveSessionHistoryRecord() async {
    try {
      final completedAt = DateTime.now();
      final averageResponseSeconds = _totalAttempts == 0
          ? 0.0
          : _sessionTimeSpentMilliseconds / _totalAttempts / 1000.0;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(_sessionUserId)
          .collection('quiz_sessions')
          .doc(_quizSessionId)
          .set({
            'sessionId': _quizSessionId,
            'userId': _sessionUserId,
            'displayName': _currentPlayerDisplayName(),
            'difficulty': _selectedDifficulty ?? 'medium',
            'correctCount': _correctCount,
            'attemptCount': _totalAttempts,
            'totalQuestions': _quizzes.length,
            'accuracy': _totalAttempts == 0
                ? 0.0
                : _correctCount / _totalAttempts,
            'averageResponseSeconds': averageResponseSeconds,
            'completedAt': completedAt,
            'updatedAt': completedAt,
          }, SetOptions(merge: true))
          .timeout(_firestoreWriteTimeout);
    } catch (e) {
      debugPrint('Error saving session history record: $e');
    }
  }

  String _resolveUserDisplayName(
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

    if (fallbackUserId == _sessionUserId) {
      return _currentPlayerDisplayName();
    }

    return _fallbackDisplayName(fallbackUserId);
  }

  List<_LeaderboardEntry> _buildLobbyLeaderboardEntries(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final entries = <_LeaderboardEntry>[];

    for (final doc in docs) {
      final data = doc.data();
      final userId = doc.id.trim();
      if (userId.isEmpty) {
        continue;
      }

      final correctCount =
          (data['quizCorrectCount'] as num?)?.toInt() ??
          (data['totalScore'] as num?)?.toInt() ??
          0;
      final attemptCount =
          (data['quizAttemptCount'] as num?)?.toInt() ??
          (data['quizQuestionsAnswered'] as num?)?.toInt() ??
          0;
      if (attemptCount == 0) {
        continue;
      }

      entries.add(
        _LeaderboardEntry(
          userId: userId,
          displayName: _resolveUserDisplayName(data, userId),
          photoUrl: _resolveLeaderboardPhotoUrl(data),
          correctCount: correctCount,
          attemptCount: attemptCount,
          lastPlayedAt: _parseLeaderboardTimestamp(
            data['quizLastPlayedAt'] ?? data['updatedAt'],
          ),
        ),
      );
    }

    entries.sort((left, right) {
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
    });

    return entries.take(_lobbyTopScoreDisplayLimit).toList();
  }

  void _startQuizFromLobby() {
    _showDifficultySelectionDialog();
  }

  Widget _buildLobbyLeaderboardTile({
    required int rank,
    required _LeaderboardEntry entry,
    required bool isLast,
  }) {
    final isCurrentUser = entry.userId == _sessionUserId;
    final rankColor = _leaderboardRankColor(rank);

    return Container(
      margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? _brandPrimary.withOpacity(0.08)
            : _brandSurfaceAlt.withOpacity(0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrentUser
              ? _brandPrimary
              : _brandAccentSoft.withOpacity(0.7),
        ),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _LeaderboardAvatar(
                displayName: entry.displayName,
                photoUrl: entry.photoUrl,
                size: 46,
                borderColor: rankColor,
              ),
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: rankColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      '$rank',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
                          color: _brandText,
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
                          color: _brandSurfaceMuted.withOpacity(0.72),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _brandPrimary.withOpacity(0.2),
                          ),
                        ),
                        child: const Text(
                          'You',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _brandPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${entry.correctCount} correct out of ${entry.attemptCount}',
                  style: const TextStyle(fontSize: 12, color: _brandTextMuted),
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
                  color: _brandPrimary,
                ),
              ),
              Text(
                'accuracy',
                style: const TextStyle(fontSize: 11, color: _brandTextMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLobbyTipRow(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline, size: 18, color: _brandAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: _brandTextMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLobbyHowItWorksCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _brandSurface.withOpacity(0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _brandAccentSoft.withOpacity(0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How it works',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _brandText,
            ),
          ),
          const SizedBox(height: 10),
          _buildLobbyTipRow('1. Tap Start Quiz.'),
          _buildLobbyTipRow('2. Pick Easy, Medium, or Hard.'),
          _buildLobbyTipRow('3. Answer each question and view your summary.'),
        ],
      ),
    );
  }

  Widget _buildLobbyLeaderboardHeroCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_brandPrimary.withOpacity(0.96), _brandSecondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _brandPrimary.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Leaderboard First',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Top scores from signed-in Firebase users update live.',
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withOpacity(0.92),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [_badgeWidget('Live Scores', _brandAccentSoft)],
          ),
        ],
      ),
    );
  }

  Widget _buildLobbyTopScoresCard() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _lobbyLeaderboardStream,
      builder: (context, snapshot) {
        final isLoading =
            snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        final leaderboardEntries = snapshot.hasData
            ? _buildLobbyLeaderboardEntries(snapshot.data!.docs)
            : <_LeaderboardEntry>[];

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _brandSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _brandAccentSoft.withOpacity(0.7)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _brandAccentSoft.withOpacity(0.22),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.emoji_events_rounded,
                      color: _brandAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Top Scores',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _brandText,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Top 20 players, updated live.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _brandTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isLoading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _brandPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (snapshot.hasError)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _brandSurfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _brandAccentSoft.withOpacity(0.6),
                    ),
                  ),
                  child: Text(
                    'The leaderboard could not be loaded right now.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: _brandTextMuted,
                    ),
                  ),
                )
              else if (leaderboardEntries.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _brandSurfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _brandAccentSoft.withOpacity(0.6),
                    ),
                  ),
                  child: Text(
                    isLoading
                        ? 'Loading leaderboard...'
                        : 'No leaderboard data yet. Start a quiz to create the first score.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: _brandTextMuted,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: _boundedScrollableListHeight(
                    itemCount: leaderboardEntries.length,
                    maxVisibleItems: _topScoresVisibleItems,
                    tileExtent: 76,
                    separatorExtent: 10,
                  ),
                  child: Scrollbar(
                    thumbVisibility:
                        leaderboardEntries.length > _topScoresVisibleItems,
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: leaderboardEntries.length,
                      physics: const ClampingScrollPhysics(),
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final entry = leaderboardEntries[index];
                        return _buildLobbyLeaderboardTile(
                          rank: index + 1,
                          entry: entry,
                          isLast: index == leaderboardEntries.length - 1,
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _openRecentSessionSummary(_QuizSessionHistoryEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => QuizSessionSummaryScreen(
          correctCount: entry.correctCount,
          totalAttempts: entry.attemptCount,
          totalQuestions: entry.totalQuestions,
          difficulty: entry.difficulty,
          sessionUserId: _sessionUserId,
          sessionUserDisplayName: entry.displayName,
          sessionId: entry.sessionId,
        ),
      ),
    );
  }

  Widget _buildRecentSessionTile(
    _QuizSessionHistoryEntry entry, {
    required bool isLast,
  }) {
    final color = _difficultyAccentColor(entry.difficulty);
    final accuracy = entry.accuracy.clamp(0.0, 1.0);
    final isPerfect = entry.missedCount == 0;

    return InkWell(
      onTap: () => _openRecentSessionSummary(entry),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.14)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.history_rounded, size: 20, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_difficultyDisplayLabel(entry.difficulty)} Session',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _brandText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatHistoryDate(entry.completedAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: _brandTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: color),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: color.withOpacity(0.18)),
                  ),
                  child: Text(
                    _difficultyDisplayLabel(entry.difficulty).toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${entry.correctCount}/${entry.totalQuestions} correct',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _brandText,
                    ),
                  ),
                ),
                Text(
                  '${(accuracy * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: accuracy,
                minHeight: 8,
                backgroundColor: _brandSurface,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  isPerfect ? 'Perfect run' : '${entry.missedCount} missed',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                const Spacer(),
                Text(
                  'Avg ${entry.averageResponseSeconds.toStringAsFixed(1)}s',
                  style: const TextStyle(fontSize: 12, color: _brandTextMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLobbyRecentSessionsCard() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _recentSessionStream,
      builder: (context, snapshot) {
        final isLoading =
            snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;
        final recentSessions = snapshot.hasData
            ? _buildRecentSessionEntries(snapshot.data!.docs)
            : <_QuizSessionHistoryEntry>[];

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _brandSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _brandAccentSoft.withOpacity(0.7)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _brandSurfaceMuted.withOpacity(0.72),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.auto_graph_rounded,
                      color: _brandPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recent Sessions',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _brandText,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Sessions from the last 3 days.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _brandTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isLoading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _brandPrimary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (snapshot.hasError)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _brandSurfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _brandAccentSoft.withOpacity(0.6),
                    ),
                  ),
                  child: Text(
                    'Your quiz history could not be loaded right now.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: _brandTextMuted,
                    ),
                  ),
                )
              else if (recentSessions.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _brandSurfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _brandAccentSoft.withOpacity(0.6),
                    ),
                  ),
                  child: Text(
                    isLoading
                        ? 'Loading recent sessions...'
                        : 'Finish a quiz to see your progress from the last $_recentSessionRetentionDays days.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: _brandTextMuted,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: _boundedScrollableListHeight(
                    itemCount: recentSessions.length,
                    maxVisibleItems: _recentSessionsVisibleItems,
                    tileExtent: 164,
                    separatorExtent: 10,
                  ),
                  child: Scrollbar(
                    thumbVisibility:
                        recentSessions.length > _recentSessionsVisibleItems,
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: recentSessions.length,
                      physics: const ClampingScrollPhysics(),
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final entry = recentSessions[index];
                        return _buildRecentSessionTile(
                          entry,
                          isLast: index == recentSessions.length - 1,
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuizLobbyOrdered() {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Lobby'),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        backgroundColor: _brandPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_brandSurfaceAlt, _brandSurface],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLobbyLeaderboardHeroCard(),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _startQuizFromLobby,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text(
                      'Start Quiz',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brandAccent,
                      foregroundColor: _brandPrimary,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildLobbyRecentSessionsCard(),
                const SizedBox(height: 16),
                _buildLobbyTopScoresCard(),
                const SizedBox(height: 16),
                _buildLobbyHowItWorksCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Generate multiple quizzes from local lesson assets.
  Future<void> _generateQuizzes() async {
    if (!mounted) return;

    _cancelCountdownFlow();
    _sessionTimeSpentMilliseconds = 0;

    setState(() {
      _isLoading = true;
      _showResult = false;
      _selectedAnswer = null;
      _answered = false;
      _countdownSecondsRemaining = 0;
      _isCountdownVisible = false;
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

  void _stopCountdownAudio() {
    unawaited(_countdownPlayer.stop());
  }

  void _stopFeedbackAudio() {
    unawaited(_feedbackPlayer.stop());
  }

  void _cancelCountdownFlow() {
    _countdownTimer?.cancel();
    _revealTimer?.cancel();
    _stopCountdownAudio();
    _stopFeedbackAudio();
  }

  Future<void> _startAnswerCountdown(bool isCorrect) async {
    _cancelCountdownFlow();

    if (!mounted) {
      return;
    }

    setState(() {
      _countdownSecondsRemaining = _countdownDurationSeconds;
      _isCountdownVisible = true;
      _showResult = false;
    });

    try {
      await _countdownPlayer.stop();
      await _countdownPlayer.play(AssetSource(_countdownAudioAsset));
    } catch (e) {
      debugPrint('Error playing countdown audio: $e');
    }

    if (!mounted || !_answered) {
      return;
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_countdownSecondsRemaining <= 1) {
        timer.cancel();
        _scheduleReveal(isCorrect);
        return;
      }

      setState(() {
        _countdownSecondsRemaining--;
      });
    });
  }

  void _scheduleReveal(bool isCorrect) {
    if (!mounted) {
      return;
    }

    _countdownTimer?.cancel();
    setState(() {
      _countdownSecondsRemaining = 0;
    });

    _revealTimer?.cancel();
    _revealTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || !_answered) {
        return;
      }

      setState(() {
        _isCountdownVisible = false;
        _showResult = true;
      });

      unawaited(_playOutcomeSound(isCorrect));
    });
  }

  Future<void> _playOutcomeSound(bool isCorrect) async {
    try {
      await _feedbackPlayer.stop();
      await _feedbackPlayer.play(
        AssetSource(isCorrect ? _correctAudioAsset : _wrongAudioAsset),
      );
    } catch (e) {
      debugPrint('Error playing answer feedback audio: $e');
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
          supplementalCount: 5,
          choiceCount: 4,
        );
      case 'medium':
        return const _DifficultyConfig(
          letterStartIndex: 8,
          letterEndExclusive: 18,
          numberStart: 5,
          numberEndInclusive: 7,
          supplementalCount: 7,
          choiceCount: 4,
        );
      case 'hard':
        return const _DifficultyConfig(
          letterStartIndex: 18,
          letterEndExclusive: 26,
          numberStart: 8,
          numberEndInclusive: 10,
          supplementalCount: 0,
          choiceCount: 5,
        );
      default:
        return const _DifficultyConfig(
          letterStartIndex: 0,
          letterEndExclusive: 26,
          numberStart: 1,
          numberEndInclusive: 10,
          supplementalCount: 10,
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
        assetPath: 'lib/learnscreens/Letters/videos/$letter.webp',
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
          assetPath: 'lib/learnscreens/numbers/videos/$number.webp',
          category: _FlashcardCategory.number,
        );
      },
    );
  }

  List<_FlashcardAssetItem> _buildSupplementalItems({int? count}) {
    final shuffled =
        _supplementalSignSpecs
            .map(
              (spec) => _FlashcardAssetItem(
                id: spec.id,
                answer: spec.answer,
                assetPath: spec.assetPath,
                category: _FlashcardCategory.wordPhrase,
              ),
            )
            .toList()
          ..shuffle(_random);

    if (count == null || count <= 0 || count >= shuffled.length) {
      return shuffled;
    }

    return shuffled.take(count).toList();
  }

  List<_FlashcardAssetItem> _buildAvailableAssetItems(String difficulty) {
    if (difficulty == 'hard') {
      return _buildSupplementalItems();
    }

    final config = _difficultyConfig(difficulty);
    return [
      ..._buildLetterItems(config.letterStartIndex, config.letterEndExclusive),
      ..._buildNumberItems(config.numberStart, config.numberEndInclusive),
      ..._buildSupplementalItems(count: config.supplementalCount),
    ];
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
    // Keep a stable internal tag for saved quiz results without exposing a language selector.
    const quizLanguage = 'general';

    return selectedItems.map((item) {
      return _FlashcardQuiz(
        id: '${now}_${item.id}',
        assetId: item.id,
        questionText: item.questionText,
        correctWord: item.answer,
        choices: _buildChoices(item, availableItems, config.choiceCount),
        difficulty: difficulty,
        language: quizLanguage,
        mediaAssetPath: item.assetPath,
      );
    }).toList();
  }

  Future<void> _openSessionSummaryScreen() async {
    if (!mounted) return;

    unawaited(_saveSessionHistoryRecord());

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => QuizSessionSummaryScreen(
          correctCount: _correctCount,
          totalAttempts: _totalAttempts,
          totalQuestions: _quizzes.length,
          difficulty: _selectedDifficulty ?? 'medium',
          sessionUserId: _sessionUserId,
          sessionUserDisplayName: _currentPlayerDisplayName(),
          sessionId: _quizSessionId,
        ),
      ),
    );
  }

  void _resetSession() {
    _cancelCountdownFlow();
    _sessionTimeSpentMilliseconds = 0;
    setState(() {
      _currentQuizIndex = 0;
      _correctCount = 0;
      _totalAttempts = 0;
      _showResult = false;
      _selectedAnswer = null;
      _answered = false;
      _countdownSecondsRemaining = 0;
      _isCountdownVisible = false;
    });
    _timer.reset();
    _generateQuizzes();
  }

  /// Handle user selecting an answer
  Future<void> _selectAnswer(String choice) async {
    if (_answered) return;

    _cancelCountdownFlow();

    final currentQuiz = _quizzes[_currentQuizIndex];
    final isCorrect = choice == currentQuiz.correctWord;
    setState(() {
      _selectedAnswer = choice;
      _answered = true;
      _showResult = false;
      _totalAttempts++;
      _countdownSecondsRemaining = _countdownDurationSeconds;
      _isCountdownVisible = true;
    });

    if (isCorrect) {
      setState(() => _correctCount++);
    }

    // Save result to Firestore
    unawaited(_startAnswerCountdown(isCorrect));
    await _saveQuizResult(currentQuiz, choice, isCorrect);
  }

  void _skipQuestion() {
    if (_answered) return;

    _cancelCountdownFlow();

    final currentQuiz = _quizzes[_currentQuizIndex];

    setState(() {
      _answered = true;
      _showResult = false;
      _selectedAnswer = null;
      _totalAttempts++;
      _countdownSecondsRemaining = 0;
      _isCountdownVisible = false;
    });

    unawaited(_saveQuizResult(currentQuiz, 'Skipped', false));
    _nextQuiz();
  }

  Future<void> _updateLeaderboardStats(bool isCorrect) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null || currentUser.isAnonymous) {
      return;
    }

    try {
      final now = DateTime.now();
      final userDoc = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid);
      final snapshot = await userDoc.get().timeout(_firestoreWriteTimeout);
      final data = snapshot.data();
      final displayName = _resolveUserDisplayName(data, currentUser.uid);

      await userDoc
          .set({
            'userId': currentUser.uid,
            'displayName': displayName,
            'email': currentUser.email ?? data?['email'] ?? '',
            'photoURL': currentUser.photoURL ?? data?['photoURL'] ?? '',
            'quizCorrectCount': FieldValue.increment(isCorrect ? 1 : 0),
            'quizAttemptCount': FieldValue.increment(1),
            'totalScore': FieldValue.increment(isCorrect ? 1 : 0),
            'quizLastPlayedAt': now,
            'updatedAt': now,
          }, SetOptions(merge: true))
          .timeout(_firestoreWriteTimeout);
    } catch (e) {
      debugPrint('Error updating leaderboard stats: $e');
    }
  }

  /// Save quiz result to Firestore
  Future<void> _saveQuizResult(
    _FlashcardQuiz quiz,
    String userAnswer,
    bool isCorrect,
  ) async {
    try {
      final currentUser = _auth.currentUser;
      final userId = currentUser?.uid ?? _sessionUserId;
      final displayName = _currentPlayerDisplayName();
      final questionTimeSpentMs = _timer.elapsedMilliseconds;
      _sessionTimeSpentMilliseconds += questionTimeSpentMs;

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
        timeSpent: questionTimeSpentMs,
        completedAt: DateTime.now(),
      );

      // Save to Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('quiz_results')
          .doc(result.id)
          .set({
            ...result.toMap(),
            'displayName': displayName,
            'quizSessionId': _quizSessionId,
          })
          .timeout(_firestoreWriteTimeout);

      await _updateLeaderboardStats(isCorrect);

      debugPrint('Quiz result saved to Firestore: ${result.id}');
    } catch (e) {
      debugPrint('Error saving quiz result: $e');
    }
  }

  /// Move to next quiz
  void _nextQuiz() {
    final currentQuiz = _quizzes[_currentQuizIndex];
    _cancelCountdownFlow();

    setState(() {
      _showResult = false;
      _selectedAnswer = null;
      _answered = false;
      _countdownSecondsRemaining = 0;
      _isCountdownVisible = false;
    });

    if (_currentQuizIndex < _quizzes.length - 1) {
      _lastQuizAssetId = currentQuiz.assetId;
      setState(() => _currentQuizIndex++);
      _timer.reset();
      _timer.start();
    } else {
      _lastQuizAssetId = currentQuiz.assetId;
      unawaited(_openSessionSummaryScreen());
    }
  }

  @override
  void dispose() {
    _cancelCountdownFlow();
    unawaited(_countdownPlayer.dispose());
    _timer.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedDifficulty == null) {
      return _buildQuizLobbyOrdered();
    }

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Loading Quizzes...'),
          backgroundColor: _brandPrimary,
          foregroundColor: Colors.white,
        ),
        backgroundColor: _brandSurfaceAlt,
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(_brandPrimary),
          ),
        ),
      );
    }

    if (_quizzes.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('No Quizzes Available'),
          backgroundColor: _brandPrimary,
          foregroundColor: Colors.white,
        ),
        backgroundColor: _brandSurfaceAlt,
        body: const Center(
          child: Text(
            'Failed to generate quizzes. Please try again.',
            style: TextStyle(color: _brandText),
          ),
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
              backgroundColor: _brandSurface,
              surfaceTintColor: Colors.transparent,
              title: const Text('Exit Session?'),
              content: const Text('Your progress will be lost.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  style: TextButton.styleFrom(foregroundColor: _brandPrimary),
                  child: const Text('Continue'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: TextButton.styleFrom(foregroundColor: _brandAccent),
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
        backgroundColor: _brandSurfaceAlt,
        appBar: AppBar(
          title: const Text('Sign Language Quiz'),
          backgroundColor: _brandPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                _buildQuestionProgressCard(),
                const SizedBox(height: 14),
                // Quiz question and local media asset
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _brandSurfaceMuted.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _brandAccentSoft.withOpacity(0.9),
                    ),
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
                            color: _brandText,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _brandSurface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _brandAccentSoft.withOpacity(0.8),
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
                if (_isCountdownVisible) ...[
                  const SizedBox(height: 20),
                  _buildCountdownCard(),
                ] else if (_showResult) ...[
                  const SizedBox(height: 20),
                  _buildAnswerRevealCard(currentQuiz),
                ],
                if (_showResult) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _nextQuiz,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _brandAccent,
                        foregroundColor: _brandPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text(
                        'Proceed',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 32),

                // Multiple Choice Options
                Text(
                  'Choose the correct answer',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: _brandText,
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
                if (!_answered) ...[
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _skipQuestion,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: _brandPrimary.withOpacity(0.22),
                        ),
                        foregroundColor: _brandPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.skip_next_rounded),
                      label: const Text(
                        'Skip Question',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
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
      style: const TextStyle(fontSize: 14, height: 1.6, color: _brandText),
    );
  }

  Widget _buildQuestionProgressCard() {
    final currentQuestionNumber = _currentQuizIndex + 1;
    final totalQuestions = _quizzes.length;
    final progress = totalQuestions == 0
        ? 0.0
        : currentQuestionNumber / totalQuestions;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _brandSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _brandAccentSoft.withOpacity(0.7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Question $currentQuestionNumber of $totalQuestions',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _brandText,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 9,
              value: progress,
              backgroundColor: _brandSurfaceMuted.withOpacity(0.85),
              valueColor: const AlwaysStoppedAnimation<Color>(_brandPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownCard() {
    final progress = _countdownDurationSeconds == 0
        ? 0.0
        : _countdownSecondsRemaining / _countdownDurationSeconds;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_brandSecondary, _brandPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _brandPrimary.withOpacity(0.18),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(
            Icons.notifications_active_rounded,
            color: Colors.white,
            size: 28,
          ),
          const SizedBox(height: 10),
          const Text(
            'Countdown',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, animation) {
              return ScaleTransition(scale: animation, child: child);
            },
            child: Text(
              '$_countdownSecondsRemaining',
              key: ValueKey<int>(_countdownSecondsRemaining),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 72,
                height: 1,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 10,
              value: progress,
              backgroundColor: Colors.white.withOpacity(0.22),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'The answer will appear when the countdown hits zero.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: Colors.white.withOpacity(0.92),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerRevealCard(_FlashcardQuiz currentQuiz) {
    final isCorrect = _selectedAnswer == currentQuiz.correctWord;
    final backgroundColor = isCorrect
        ? _brandSuccess.withOpacity(0.12)
        : Colors.red.withOpacity(0.10);
    final borderColor = isCorrect ? _brandSuccess : Colors.red;
    final titleColor = isCorrect ? _brandSuccess : Colors.red[700];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isCorrect ? Icons.check_circle : Icons.cancel,
                color: borderColor,
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                isCorrect ? 'Correct!' : 'Incorrect',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: titleColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Your answer: ${_selectedAnswer ?? '-'}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _brandText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Correct answer: ${currentQuiz.correctWord}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: borderColor,
            ),
          ),
        ],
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
    Color backgroundColor = _brandSurface;
    Color borderColor = _brandAccentSoft.withOpacity(0.8);
    Color textColor = _brandText;

    if (showResult) {
      if (isCorrect) {
        backgroundColor = _brandSuccess.withOpacity(0.14);
        borderColor = _brandSuccess;
        textColor = _brandSuccess;
      } else if (isSelected) {
        backgroundColor = Colors.red.withOpacity(0.2);
        borderColor = Colors.red;
        textColor = Colors.red[800] ?? Colors.red;
      }
    } else if (isSelected) {
      backgroundColor = _brandSurfaceMuted.withOpacity(0.72);
      borderColor = _brandPrimary.withOpacity(0.5);
      textColor = _brandPrimary;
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
                  const Icon(
                    Icons.check_circle,
                    color: _brandSuccess,
                    size: 24,
                  ),
                if (showResult && isSelected && !isCorrect)
                  const Icon(Icons.cancel, color: Colors.red, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Badge widget for difficulty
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
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: _brandSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Choose Difficulty',
          style: TextStyle(color: _brandText),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pick a level to start the quiz.',
              style: const TextStyle(fontSize: 13, color: _brandTextMuted),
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
        backgroundColor: isSelected ? _brandPrimary : _brandSurfaceAlt,
        foregroundColor: isSelected ? Colors.white : _brandText,
        elevation: isSelected ? 3 : 0,
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(
          color: isSelected ? _brandPrimary : _brandAccentSoft.withOpacity(0.8),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      child: Text(
        title,
        style: TextStyle(
          color: isSelected ? Colors.white : _brandText,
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
  final String sessionUserId;
  final String sessionUserDisplayName;
  final String sessionId;

  const QuizSessionSummaryScreen({
    super.key,
    required this.correctCount,
    required this.totalAttempts,
    required this.totalQuestions,
    required this.difficulty,
    required this.sessionUserId,
    required this.sessionUserDisplayName,
    required this.sessionId,
  });

  @override
  State<QuizSessionSummaryScreen> createState() =>
      _QuizSessionSummaryScreenState();
}

class _QuizSessionSummaryScreenState extends State<QuizSessionSummaryScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _progressStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _leaderboardStream;

  @override
  void initState() {
    super.initState();
    _progressStream = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.sessionUserId)
        .collection('quiz_results')
        .where('quizSessionId', isEqualTo: widget.sessionId)
        .snapshots();

    _leaderboardStream = FirebaseFirestore.instance
        .collection('users')
        .snapshots();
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

  _LeaderboardEntry _buildCurrentSessionEntry() {
    return _LeaderboardEntry(
      userId: widget.sessionUserId,
      displayName: widget.sessionUserDisplayName,
      photoUrl: FirebaseAuth.instance.currentUser?.photoURL,
      correctCount: widget.correctCount,
      attemptCount: widget.totalAttempts,
      lastPlayedAt: DateTime.now(),
    );
  }

  bool _isRelevantResult(Map<String, dynamic> data) {
    return data['difficulty'] == widget.difficulty;
  }

  bool _isNumberAnswer(String answer) {
    return RegExp(r'^\d+$').hasMatch(answer);
  }

  bool _isLetterAnswer(String answer) {
    return RegExp(r'^[A-Za-z]$').hasMatch(answer.trim());
  }

  List<_LeaderboardEntry> _buildLeaderboardEntriesFromDocs(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final entries = <_LeaderboardEntry>[];

    for (final doc in docs) {
      final data = doc.data();
      final userId = doc.id.trim();
      if (userId.isEmpty) {
        continue;
      }

      final correctCount =
          (data['quizCorrectCount'] as num?)?.toInt() ??
          (data['totalScore'] as num?)?.toInt() ??
          0;
      final attemptCount =
          (data['quizAttemptCount'] as num?)?.toInt() ??
          (data['quizQuestionsAnswered'] as num?)?.toInt() ??
          0;
      if (attemptCount == 0) {
        continue;
      }

      entries.add(
        _LeaderboardEntry(
          userId: userId,
          displayName: _resolveLeaderboardDisplayName(data, userId),
          photoUrl: _resolveLeaderboardPhotoUrl(data),
          correctCount: correctCount,
          attemptCount: attemptCount,
          lastPlayedAt: _parseCompletedAt(
            data['quizLastPlayedAt'] ?? data['updatedAt'],
          ),
        ),
      );
    }

    entries.sort((left, right) {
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
    });

    if (widget.totalAttempts > 0 &&
        !entries.any((entry) => entry.userId == widget.sessionUserId)) {
      entries.add(_buildCurrentSessionEntry());
    }

    if (entries.isEmpty && widget.totalAttempts > 0) {
      entries.add(_buildCurrentSessionEntry());
    }

    return entries;
  }

  _ProgressPreviewData _buildProgressPreviewData(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final relevantDocs = docs
        .where((doc) => _isRelevantResult(doc.data()))
        .toList();

    if (relevantDocs.isEmpty) {
      final overallAccuracy = widget.totalAttempts == 0
          ? 0.0
          : widget.correctCount / widget.totalAttempts;
      return _ProgressPreviewData(
        totalAttempts: widget.totalAttempts,
        correctCount: widget.correctCount,
        wrongCount: math.max(widget.totalAttempts - widget.correctCount, 0),
        accuracy: overallAccuracy,
        averageResponseSeconds: 0.0,
        letters: const _ProgressAreaStats(
          label: 'Letters',
          attempts: 0,
          correctCount: 0,
        ),
        numbers: const _ProgressAreaStats(
          label: 'Numbers',
          attempts: 0,
          correctCount: 0,
        ),
        wordPhrases: const _ProgressAreaStats(
          label: _supplementalCategoryLabel,
          attempts: 0,
          correctCount: 0,
        ),
        weakItems: const <_ProgressFocusItem>[],
        recommendations: <String>[
          'Complete a few more rounds to unlock personalized insights.',
        ],
      );
    }

    final letters = _LeaderboardAccumulator();
    final numbers = _LeaderboardAccumulator();
    final wordPhrases = _LeaderboardAccumulator();
    final itemStats = <String, _LeaderboardAccumulator>{};
    var correctCount = 0;
    var timeSpentTotalMs = 0;

    for (final doc in relevantDocs) {
      final data = doc.data();
      final isCorrect = data['isCorrect'] == true;
      final correctWord = (data['correctWord'] as String?)?.trim() ?? '';
      final category = _isNumberAnswer(correctWord)
          ? numbers
          : _isLetterAnswer(correctWord)
          ? letters
          : wordPhrases;

      category.attemptCount += 1;
      if (isCorrect) {
        category.correctCount += 1;
      }

      final itemKey = correctWord.isEmpty ? 'Unknown' : correctWord;
      final itemAccumulator = itemStats.putIfAbsent(
        itemKey,
        _LeaderboardAccumulator.new,
      );
      itemAccumulator.attemptCount += 1;
      if (isCorrect) {
        itemAccumulator.correctCount += 1;
      }

      correctCount += isCorrect ? 1 : 0;
      timeSpentTotalMs += (data['timeSpent'] as num?)?.toInt() ?? 0;
    }

    final totalAttempts = relevantDocs.length;
    final wrongCount = math.max(totalAttempts - correctCount, 0);
    final accuracy = totalAttempts == 0 ? 0.0 : correctCount / totalAttempts;
    final averageResponseSeconds = totalAttempts == 0
        ? 0.0
        : (timeSpentTotalMs / totalAttempts) / 1000.0;

    final letterStats = _ProgressAreaStats(
      label: 'Letters',
      attempts: letters.attemptCount,
      correctCount: letters.correctCount,
    );
    final numberStats = _ProgressAreaStats(
      label: 'Numbers',
      attempts: numbers.attemptCount,
      correctCount: numbers.correctCount,
    );
    final wordPhraseStats = _ProgressAreaStats(
      label: _supplementalCategoryLabel,
      attempts: wordPhrases.attemptCount,
      correctCount: wordPhrases.correctCount,
    );

    final measuredAreas = [
      letterStats,
      numberStats,
      wordPhraseStats,
    ].where((area) => area.attempts > 0).toList();

    final strongestArea = measuredAreas.isEmpty
        ? letterStats
        : measuredAreas.reduce(
            (left, right) => left.accuracy >= right.accuracy ? left : right,
          );
    final weakestArea = measuredAreas.isEmpty
        ? letterStats
        : measuredAreas.reduce(
            (left, right) => left.accuracy <= right.accuracy ? left : right,
          );

    final weakItems =
        itemStats.entries
            .map(
              (entry) => _ProgressFocusItem(
                label: entry.key,
                attempts: entry.value.attemptCount,
                correctCount: entry.value.correctCount,
              ),
            )
            .where((item) => item.missedCount > 0)
            .toList()
          ..sort((left, right) {
            final missedCompare = right.missedCount.compareTo(left.missedCount);
            if (missedCompare != 0) {
              return missedCompare;
            }

            final accuracyCompare = left.accuracy.compareTo(right.accuracy);
            if (accuracyCompare != 0) {
              return accuracyCompare;
            }

            return right.attempts.compareTo(left.attempts);
          });

    final recommendations = <String>{
      if (weakestArea.attempts > 0)
        'Focus on ${weakestArea.label.toLowerCase()} to raise your accuracy.',
      if (weakItems.isNotEmpty)
        'Review ${weakItems.take(3).map((item) => item.label).join(', ')} next.',
      if (averageResponseSeconds > 4)
        'Try to answer a little faster to build confidence.',
      if (wrongCount > correctCount)
        'Rewatch the sign before choosing when you are unsure.',
      if (strongestArea.attempts > 0)
        'Your strongest area right now is ${strongestArea.label.toLowerCase()}.',
    }.toList();

    return _ProgressPreviewData(
      totalAttempts: totalAttempts,
      correctCount: correctCount,
      wrongCount: wrongCount,
      accuracy: accuracy,
      averageResponseSeconds: averageResponseSeconds,
      letters: letterStats,
      numbers: numberStats,
      wordPhrases: wordPhraseStats,
      weakItems: weakItems,
      recommendations: recommendations,
    );
  }

  Map<String, List<_ProgressFocusItem>> _groupWeakItemsByCategory(
    Iterable<_ProgressFocusItem> items,
  ) {
    final grouped = <String, List<_ProgressFocusItem>>{
      'Letters': <_ProgressFocusItem>[],
      'Numbers': <_ProgressFocusItem>[],
      _supplementalCategoryLabel: <_ProgressFocusItem>[],
    };

    for (final item in items) {
      final label = _isNumberAnswer(item.label)
          ? 'Numbers'
          : _isLetterAnswer(item.label)
          ? 'Letters'
          : _supplementalCategoryLabel;
      grouped[label]!.add(item);
    }

    return grouped;
  }

  Widget _buildPracticeCategoryCard(
    _ProgressAreaStats stats,
    List<_ProgressFocusItem> items,
    Color color,
    IconData icon,
  ) {
    final missedItems = items.where((item) => item.missedCount > 0).toList();
    final hasData = stats.attempts > 0;
    final accuracy = stats.accuracy.clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  stats.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  softWrap: true,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _brandText,
                  ),
                ),
              ),
              Text(
                '${stats.wrongCount} missed',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            hasData
                ? '${(accuracy * 100).toStringAsFixed(0)}% accuracy'
                : 'No data yet',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _brandTextMuted,
            ),
          ),
          const SizedBox(height: 10),
          if (missedItems.isEmpty)
            Text(
              hasData
                  ? 'No incorrect answers in this category yet.'
                  : 'Answer a few questions to see category insights here.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: _brandTextMuted),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: missedItems
                  .map((item) => _buildFocusChip(item, color))
                  .toList(),
            ),
        ],
      ),
    );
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
    final rankColor = _leaderboardRankColor(rank);

    return Container(
      margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? _brandPrimary.withOpacity(0.08)
            : _brandSurface.withOpacity(0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrentUser
              ? _brandPrimary
              : _brandAccentSoft.withOpacity(0.8),
        ),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              _LeaderboardAvatar(
                displayName: entry.displayName,
                photoUrl: entry.photoUrl,
                size: 46,
                borderColor: rankColor,
              ),
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: rankColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      '$rank',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
                          color: _brandText,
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
                          color: _brandSurfaceMuted.withOpacity(0.72),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _brandPrimary.withOpacity(0.2),
                          ),
                        ),
                        child: const Text(
                          'You',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _brandPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${entry.correctCount} correct out of ${entry.attemptCount}',
                  style: const TextStyle(fontSize: 12, color: _brandTextMuted),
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
                  color: _brandPrimary,
                ),
              ),
              Text(
                'accuracy',
                style: const TextStyle(fontSize: 11, color: _brandTextMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgressPreviewCard(
    _ProgressPreviewData data, {
    required bool isLoading,
  }) {
    final categoryItems = [data.letters, data.numbers, data.wordPhrases];
    final groupedWeakItems = _groupWeakItemsByCategory(data.weakItems);
    final completedLabel = '${(data.accuracy * 100).toStringAsFixed(0)}%';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _brandSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _brandAccentSoft.withOpacity(0.7)),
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
              const Icon(Icons.auto_graph_rounded, color: _brandPrimary),
              const SizedBox(width: 8),
              const Text(
                'Progress Preview',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _brandText,
                ),
              ),
              const Spacer(),
              if (isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(_brandPrimary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Live insights from this session. Refreshes automatically as results are saved.',
            style: const TextStyle(fontSize: 12, color: _brandTextMuted),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: data.accuracy.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: _brandSurfaceMuted.withOpacity(0.85),
              valueColor: const AlwaysStoppedAnimation<Color>(_brandPrimary),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$completedLabel recent accuracy',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _brandText,
                ),
              ),
              Text(
                '${data.totalAttempts} attempts',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _brandTextMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final spacing = 12.0;
              final tileWidth = constraints.maxWidth >= 720
                  ? (constraints.maxWidth - (spacing * 2)) / 3
                  : constraints.maxWidth >= 500
                  ? (constraints.maxWidth - spacing) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  SizedBox(
                    width: tileWidth,
                    child: _buildAreaPreviewTile(
                      categoryItems.first,
                      _brandSuccess,
                      Icons.text_fields_rounded,
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _buildAreaPreviewTile(
                      categoryItems[1],
                      _brandPrimary,
                      Icons.format_list_numbered_rounded,
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _buildAreaPreviewTile(
                      categoryItems[2],
                      _brandAccent,
                      Icons.chat_bubble_outline_rounded,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.flag_rounded, size: 20, color: _brandAccent),
              const SizedBox(width: 8),
              const Text(
                'Needs Practice',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _brandText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (data.weakItems.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _brandSurfaceAlt,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _brandAccentSoft.withOpacity(0.6)),
              ),
              child: Text(
                'No recurring misses yet. Keep practicing to unlock specific tips.',
                style: const TextStyle(fontSize: 13, color: _brandTextMuted),
              ),
            )
          else
            Builder(
              builder: (context) {
                final maxHeight = MediaQuery.sizeOf(context).height * 0.34;
                return ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: SingleChildScrollView(
                    primary: false,
                    physics: const ClampingScrollPhysics(),
                    child: Column(
                      children: [
                        _buildPracticeCategoryCard(
                          data.letters,
                          groupedWeakItems['Letters'] ??
                              const <_ProgressFocusItem>[],
                          _brandSuccess,
                          Icons.text_fields_rounded,
                        ),
                        const SizedBox(height: 10),
                        _buildPracticeCategoryCard(
                          data.numbers,
                          groupedWeakItems['Numbers'] ??
                              const <_ProgressFocusItem>[],
                          _brandPrimary,
                          Icons.format_list_numbered_rounded,
                        ),
                        const SizedBox(height: 10),
                        _buildPracticeCategoryCard(
                          data.wordPhrases,
                          groupedWeakItems[_supplementalCategoryLabel] ??
                              const <_ProgressFocusItem>[],
                          _brandAccent,
                          Icons.chat_bubble_outline_rounded,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          if (data.recommendations.isNotEmpty) ...[
            const SizedBox(height: 16),
            Column(
              children: data.recommendations
                  .take(3)
                  .map(_buildInsightRow)
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAreaPreviewTile(
    _ProgressAreaStats stats,
    Color color,
    IconData icon,
  ) {
    final hasData = stats.attempts > 0;
    final accuracy = stats.accuracy.clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  stats.label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _brandText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            hasData ? '${(accuracy * 100).toStringAsFixed(0)}%' : 'No data',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            hasData
                ? '${stats.correctCount}/${stats.attempts} correct'
                : 'Practice this area to build a trend',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: _brandTextMuted),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: hasData ? accuracy : 0.0,
              minHeight: 8,
              backgroundColor: _brandSurface,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFocusChip(_ProgressFocusItem item, Color color) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.14)),
      ),
      child: Text(
        '${item.label} - ${item.missedCount} missed',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildInsightRow(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline, size: 18, color: _brandAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: _brandTextMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _restartQuiz() async {
    await Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, animation, secondaryAnimation) =>
            const CameraFlashcardScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        transitionsBuilder: (_, animation, secondaryAnimation, child) {
          final curvedAnimation = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          final slideAnimation = Tween<Offset>(
            begin: const Offset(0.04, 0),
            end: Offset.zero,
          ).animate(curvedAnimation);

          return FadeTransition(
            opacity: curvedAnimation,
            child: SlideTransition(position: slideAnimation, child: child),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final accuracy = widget.totalAttempts > 0
        ? ((widget.correctCount / widget.totalAttempts) * 100).toStringAsFixed(
            1,
          )
        : '0.0';
    final completion = widget.totalQuestions <= 0
        ? 1.0
        : (widget.totalAttempts / widget.totalQuestions)
              .clamp(0.0, 1.0)
              .toDouble();
    final missedCount = math.max(widget.totalAttempts - widget.correctCount, 0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quiz Summary'),
        backgroundColor: _brandPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_brandSurfaceAlt, _brandSurface],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        _brandPrimary.withOpacity(0.96),
                        _brandSecondary,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: _brandPrimary.withOpacity(0.18),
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
                          value: completion,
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
                            '${(completion * 100).toStringAsFixed(0)}% complete',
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
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _progressStream,
                  builder: (context, snapshot) {
                    final preview = _buildProgressPreviewData(
                      snapshot.data?.docs ??
                          const <QueryDocumentSnapshot<Map<String, dynamic>>>[],
                    );
                    return _buildProgressPreviewCard(
                      preview,
                      isLoading:
                          snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData,
                    );
                  },
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _brandSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _brandAccentSoft.withOpacity(0.7),
                    ),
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
                          color: _brandText,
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
                            _brandSecondary,
                          ),
                          _buildStatTile(
                            'Correct',
                            '${widget.correctCount}',
                            _brandSuccess,
                          ),
                          _buildStatTile('Missed', '$missedCount', Colors.red),
                          _buildStatTile(
                            'Accuracy',
                            '$accuracy%',
                            _brandAccent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Level: ${widget.difficulty.toUpperCase()}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: _brandTextMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _leaderboardStream,
                  builder: (context, snapshot) {
                    final isLoading =
                        snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData;
                    final leaderboardEntries = snapshot.hasData
                        ? _buildLeaderboardEntriesFromDocs(snapshot.data!.docs)
                        : const <_LeaderboardEntry>[];

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _brandSurface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _brandAccentSoft.withOpacity(0.7),
                        ),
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
                              Icon(Icons.emoji_events, color: _brandAccent),
                              const SizedBox(width: 8),
                              const Text(
                                'Live Leaderboard',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: _brandText,
                                ),
                              ),
                              const Spacer(),
                              if (isLoading)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      _brandPrimary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Updated instantly from registered Firebase users who finish this quiz.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: _brandTextMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (snapshot.hasError)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _brandSurfaceAlt,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _brandAccentSoft.withOpacity(0.6),
                                ),
                              ),
                              child: Text(
                                'The leaderboard could not be loaded right now.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: _brandTextMuted,
                                ),
                              ),
                            )
                          else if (leaderboardEntries.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _brandSurfaceAlt,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _brandAccentSoft.withOpacity(0.6),
                                ),
                              ),
                              child: Text(
                                isLoading
                                    ? 'Loading leaderboard...'
                                    : 'No leaderboard data yet. Complete a quiz to appear here.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: _brandTextMuted,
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
                                        entry.key ==
                                        leaderboardEntries.length - 1,
                                  ),
                              ],
                            ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _restartQuiz,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _brandAccent,
                          foregroundColor: _brandPrimary,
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
                          foregroundColor: _brandPrimary,
                          side: const BorderSide(color: _brandPrimary),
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
