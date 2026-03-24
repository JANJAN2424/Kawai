import 'package:cloud_firestore/cloud_firestore.dart';

/// Flashcard model for the randomized flashcard game
class Flashcard {
  final String id;
  final String word;
  final String difficulty;
  final String? imageUrl;
  final String? description;
  final String? category;
  final DateTime createdAt;
  final bool isActive;

  Flashcard({
    required this.id,
    required this.word,
    required this.difficulty,
    this.imageUrl,
    this.description,
    this.category,
    required this.createdAt,
    required this.isActive,
  });

  /// Convert Firestore document to Flashcard
  factory Flashcard.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;
    final createdAtTs = data?['createdAt'] as Timestamp?;
    return Flashcard(
      id: doc.id,
      word: data?['word'] ?? 'UNKNOWN',
      difficulty: data?['difficulty'] ?? 'easy',
      imageUrl: data?['imageUrl'],
      description: data?['description'],
      category: data?['category'],
      createdAt: createdAtTs?.toDate() ?? DateTime.now(),
      isActive: data?['isActive'] ?? true,
    );
  }

  /// Convert to Firestore-compatible Map
  Map<String, dynamic> toMap() {
    return {
      'word': word,
      'difficulty': difficulty,
      'imageUrl': imageUrl,
      'description': description,
      'category': category,
      'createdAt': createdAt,
      'isActive': isActive,
    };
  }
}

/// Flashcard Result model
class FlashcardResult {
  final String id;
  final String userId;
  final String flashcardId;
  final String word;
  final String difficulty;
  final bool recognized;
  final int confidence;
  final int attemptCount;
  final int timeSpent;
  final String? imageData;
  final DateTime createdAt;
  final DateTime updatedAt;

  FlashcardResult({
    required this.id,
    required this.userId,
    required this.flashcardId,
    required this.word,
    required this.difficulty,
    required this.recognized,
    required this.confidence,
    required this.attemptCount,
    required this.timeSpent,
    this.imageData,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Convert Firestore document to FlashcardResult
  factory FlashcardResult.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;
    final createdAtTs = data?['createdAt'] as Timestamp?;
    final updatedAtTs = data?['updatedAt'] as Timestamp?;
    return FlashcardResult(
      id: doc.id,
      userId: data?['userId'] ?? '',
      flashcardId: data?['flashcardId'] ?? '',
      word: data?['word'] ?? '',
      difficulty: data?['difficulty'] ?? 'easy',
      recognized: data?['recognized'] ?? false,
      confidence: data?['confidence'] ?? 0,
      attemptCount: data?['attemptCount'] ?? 1,
      timeSpent: data?['timeSpent'] ?? 0,
      imageData: data?['imageData'],
      createdAt: createdAtTs?.toDate() ?? DateTime.now(),
      updatedAt: updatedAtTs?.toDate() ?? DateTime.now(),
    );
  }

  /// Convert to Firestore-compatible Map
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'flashcardId': flashcardId,
      'word': word,
      'difficulty': difficulty,
      'recognized': recognized,
      'confidence': confidence,
      'attemptCount': attemptCount,
      'timeSpent': timeSpent,
      'imageData': imageData,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }
}

/// AI Recognition Response model
class HandSignRecognitionResponse {
  final bool success;
  final bool recognized;
  final int confidence;
  final String detectedWord;
  final String feedback;
  final String message;
  final Map<String, dynamic>? keypoints;

  HandSignRecognitionResponse({
    required this.success,
    required this.recognized,
    required this.confidence,
    required this.detectedWord,
    required this.feedback,
    required this.message,
    this.keypoints,
  });

  /// Convert from JSON
  factory HandSignRecognitionResponse.fromJson(Map<String, dynamic> json) {
    return HandSignRecognitionResponse(
      success: json['success'] ?? false,
      recognized: json['recognized'] ?? false,
      confidence: json['confidence'] ?? 0,
      detectedWord: json['detectedWord'] ?? 'UNKNOWN',
      feedback: json['feedback'] ?? '',
      message: json['message'] ?? '',
      keypoints: json['keypoints'],
    );
  }
}

/// Sign Language Quiz Model (AI-generated from Gemini)
class SignLanguageQuiz {
  final String id;
  final String signDescription; // Description of the sign movement
  final String correctWord; // Correct answer word
  final List<String> choices; // 4 multiple choice options (randomized)
  final String difficulty; // 'easy', 'medium', 'hard'
  final String language; // 'ASL' or 'FSL'
  final String? imageUrl; // URL to sign language image if available
  final DateTime generatedAt;

  SignLanguageQuiz({
    required this.id,
    required this.signDescription,
    required this.correctWord,
    required this.choices,
    required this.difficulty,
    required this.language,
    this.imageUrl,
    DateTime? generatedAt,
  }) : generatedAt = generatedAt ?? DateTime.now();

  SignLanguageQuiz copyWith({
    String? id,
    String? signDescription,
    String? correctWord,
    List<String>? choices,
    String? difficulty,
    String? language,
    String? imageUrl,
    DateTime? generatedAt,
  }) {
    return SignLanguageQuiz(
      id: id ?? this.id,
      signDescription: signDescription ?? this.signDescription,
      correctWord: correctWord ?? this.correctWord,
      choices: choices ?? this.choices,
      difficulty: difficulty ?? this.difficulty,
      language: language ?? this.language,
      imageUrl: imageUrl ?? this.imageUrl,
      generatedAt: generatedAt ?? this.generatedAt,
    );
  }
}

/// Sign Language Quiz Result Model
class SignLanguageQuizResult {
  final String id;
  final String userId;
  final String quizId;
  final String correctWord;
  final String userAnswer;
  final String difficulty;
  final String language;
  final bool isCorrect;
  final int timeSpent; // in seconds
  final DateTime completedAt;

  SignLanguageQuizResult({
    required this.id,
    required this.userId,
    required this.quizId,
    required this.correctWord,
    required this.userAnswer,
    required this.difficulty,
    required this.language,
    required this.isCorrect,
    required this.timeSpent,
    DateTime? completedAt,
  }) : completedAt = completedAt ?? DateTime.now();

  /// Convert to Firestore-compatible Map
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'quizId': quizId,
      'correctWord': correctWord,
      'userAnswer': userAnswer,
      'difficulty': difficulty,
      'language': language,
      'isCorrect': isCorrect,
      'timeSpent': timeSpent,
      'completedAt': completedAt,
    };
  }

  /// Convert from Firestore document
  factory SignLanguageQuizResult.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>?;
    final completedAtTs = data?['completedAt'] as Timestamp?;
    return SignLanguageQuizResult(
      id: doc.id,
      userId: data?['userId'] ?? '',
      quizId: data?['quizId'] ?? '',
      correctWord: data?['correctWord'] ?? '',
      userAnswer: data?['userAnswer'] ?? '',
      difficulty: data?['difficulty'] ?? 'easy',
      language: data?['language'] ?? 'ASL',
      isCorrect: data?['isCorrect'] ?? false,
      timeSpent: data?['timeSpent'] ?? 0,
      completedAt: completedAtTs?.toDate() ?? DateTime.now(),
    );
  }
}
