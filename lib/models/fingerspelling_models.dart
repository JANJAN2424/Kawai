import 'package:cloud_firestore/cloud_firestore.dart';

// ========== FINGERSPELLING QUESTION DATA ==========
class FingerspellingQuestion {
  final String id;
  final String word;
  final List<String> options; // A, B, C, D
  final int correctAnswer; // 0, 1, 2, 3
  final String difficulty; // 'easy', 'medium', 'hard'
  final String? imageUrl;

  FingerspellingQuestion({
    required this.id,
    required this.word,
    required this.options,
    required this.correctAnswer,
    required this.difficulty,
    this.imageUrl,
  });

  factory FingerspellingQuestion.fromMap(Map<String, dynamic> map) {
    return FingerspellingQuestion(
      id: map['id'] as String? ?? '',
      word: map['word'] as String? ?? '',
      options: List<String>.from(map['options'] as List? ?? []),
      correctAnswer: map['correctAnswer'] as int? ?? 0,
      difficulty: map['difficulty'] as String? ?? 'medium',
      imageUrl: map['imageUrl'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'word': word,
      'options': options,
      'correctAnswer': correctAnswer,
      'difficulty': difficulty,
      'imageUrl': imageUrl,
    };
  }
}

// ========== GAME SCORE DATA ==========
class GameScore {
  final String id;
  final String userId;
  final String userName;
  final int score;
  final int correctAnswers;
  final int totalQuestions;
  final double accuracy;
  final String difficulty;
  final DateTime timestamp;
  final int timeSpent; // in seconds

  GameScore({
    required this.id,
    required this.userId,
    required this.userName,
    required this.score,
    required this.correctAnswers,
    required this.totalQuestions,
    required this.accuracy,
    required this.difficulty,
    required this.timestamp,
    required this.timeSpent,
  });

  factory GameScore.fromMap(Map<String, dynamic> map) {
    return GameScore(
      id: map['id'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'Anonymous',
      score: map['score'] as int? ?? 0,
      correctAnswers: map['correctAnswers'] as int? ?? 0,
      totalQuestions: map['totalQuestions'] as int? ?? 0,
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0.0,
      difficulty: map['difficulty'] as String? ?? 'medium',
      timestamp: map['timestamp'] is Timestamp
          ? (map['timestamp'] as Timestamp).toDate()
          : DateTime.parse(map['timestamp'] as String? ?? DateTime.now().toIso8601String()),
      timeSpent: map['timeSpent'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'score': score,
      'correctAnswers': correctAnswers,
      'totalQuestions': totalQuestions,
      'accuracy': accuracy,
      'difficulty': difficulty,
      'timestamp': Timestamp.fromDate(timestamp),
      'timeSpent': timeSpent,
    };
  }
}

// ========== USER PROGRESS DATA ==========
class UserProgress {
  final String userId;
  final int totalGamesPlayed;
  final int totalScoreEarned;
  final double averageAccuracy;
  final int longestStreak;
  final int currentStreak;
  final DateTime lastPlayedDate;
  final Map<String, int> difficultyStats; // 'easy': games, 'medium': games, 'hard': games
  final int totalXP;
  final int level;
  final int badges; // Count of badges earned

  UserProgress({
    required this.userId,
    required this.totalGamesPlayed,
    required this.totalScoreEarned,
    required this.averageAccuracy,
    required this.longestStreak,
    required this.currentStreak,
    required this.lastPlayedDate,
    required this.difficultyStats,
    required this.totalXP,
    required this.level,
    required this.badges,
  });

  factory UserProgress.fromMap(Map<String, dynamic> map) {
    return UserProgress(
      userId: map['userId'] as String? ?? '',
      totalGamesPlayed: map['totalGamesPlayed'] as int? ?? 0,
      totalScoreEarned: map['totalScoreEarned'] as int? ?? 0,
      averageAccuracy: (map['averageAccuracy'] as num?)?.toDouble() ?? 0.0,
      longestStreak: map['longestStreak'] as int? ?? 0,
      currentStreak: map['currentStreak'] as int? ?? 0,
      lastPlayedDate: map['lastPlayedDate'] is Timestamp
          ? (map['lastPlayedDate'] as Timestamp).toDate()
          : DateTime.parse(map['lastPlayedDate'] as String? ?? DateTime.now().toIso8601String()),
      difficultyStats: Map<String, int>.from(map['difficultyStats'] as Map? ?? {}),
      totalXP: map['totalXP'] as int? ?? 0,
      level: map['level'] as int? ?? 1,
      badges: map['badges'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'totalGamesPlayed': totalGamesPlayed,
      'totalScoreEarned': totalScoreEarned,
      'averageAccuracy': averageAccuracy,
      'longestStreak': longestStreak,
      'currentStreak': currentStreak,
      'lastPlayedDate': Timestamp.fromDate(lastPlayedDate),
      'difficultyStats': difficultyStats,
      'totalXP': totalXP,
      'level': level,
      'badges': badges,
    };
  }
}

// ========== LEADERBOARD ENTRY ==========
class LeaderboardEntry {
  final String userId;
  final String userName;
  final int totalScore;
  final int rank;
  final double averageAccuracy;
  final int totalGames;
  final int level;

  LeaderboardEntry({
    required this.userId,
    required this.userName,
    required this.totalScore,
    required this.rank,
    required this.averageAccuracy,
    required this.totalGames,
    required this.level,
  });

  factory LeaderboardEntry.fromMap(Map<String, dynamic> map) {
    return LeaderboardEntry(
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'Anonymous',
      totalScore: map['totalScore'] as int? ?? 0,
      rank: map['rank'] as int? ?? 0,
      averageAccuracy: (map['averageAccuracy'] as num?)?.toDouble() ?? 0.0,
      totalGames: map['totalGames'] as int? ?? 0,
      level: map['level'] as int? ?? 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'totalScore': totalScore,
      'rank': rank,
      'averageAccuracy': averageAccuracy,
      'totalGames': totalGames,
      'level': level,
    };
  }
}
