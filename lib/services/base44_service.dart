import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:kamai/models/flashcard_models.dart';

class Base44Service {
  /// Base44 app domain
  static const String base44Domain = 'https://kamai.base44.app'; // ✅ lowerCamelCase

  /// Request timeout duration
  static const Duration timeout = Duration(seconds: 30);

  /// Get Firebase Auth token for request headers
  static Future<String?> _getAuthToken() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        debugPrint('No Firebase user logged in'); // ✅
        return null;
      }
      final token = await user.getIdToken();
      return token;
    } catch (e) {
      debugPrint('Error getting Firebase token: $e'); // ✅
      return null;
    }
  }

  /// Get headers with Firebase authentication
  static Future<Map<String, String>> _getHeaders() async {
    final token = await _getAuthToken();
    final headers = {'Content-Type': 'application/json'};
    if (token != null) { headers['Authorization'] = 'Bearer $token'; }
    return headers;
  }

  /// Initialize Base44 service
  static Future<void> initialize() async {
    debugPrint('Base44 Service initialized'); // ✅
  }

  /// Get random flashcards by difficulty
  ///
  /// [difficulty] - 'easy', 'medium', or 'hard'
  /// [count] - Number of flashcards to fetch (default: 5)
  /// [userId] - Firebase user ID
  static Future<List<Flashcard>> getRandomFlashcards({
    required String difficulty,
    required String userId,
    int count = 5,
  }) async {
    try {
      final url = Uri.parse('$base44Domain/functions/getRandomFlashcards'); // ✅
      final headers = await _getHeaders();

      final response = await http
          .post(
            url,
            headers: headers,
            body: jsonEncode({
              'difficulty': difficulty,
              'count': count,
              'userId': userId,
            }),
          )
          .timeout(timeout);

      debugPrint('Base44 Response (getRandomFlashcards): ${response.statusCode}'); // ✅

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['flashcards'] != null) {
          final flashcards = (data['flashcards'] as List)
              .map((f) => Flashcard(
                    id: f['id'] ?? '',
                    word: f['word'] ?? 'UNKNOWN',
                    difficulty: f['difficulty'] ?? 'easy',
                    imageUrl: f['imageUrl'],
                    description: f['description'],
                    category: f['category'],
                    createdAt: DateTime.now(),
                    isActive: true,
                  ))
              .toList();
          debugPrint('Fetched ${flashcards.length} flashcards for difficulty: $difficulty'); // ✅
          return flashcards;
        }
      }

      debugPrint('Failed to get flashcards: ${response.body}'); // ✅
      return [];
    } catch (e) {
      debugPrint('Error in getRandomFlashcards: $e'); // ✅
      return [];
    }
  }

  /// Recognize hand sign from camera image
  ///
  /// [imageBase64] - Base64 encoded image from camera
  /// [word] - Expected word being performed
  /// [difficulty] - Difficulty level
  /// [userId] - Firebase user ID
  static Future<HandSignRecognitionResponse?> recognizeHandSign({
    required String imageBase64,
    required String word,
    required String difficulty,
    required String userId,
  }) async {
    try {
      final url = Uri.parse('$base44Domain/functions/recognizeHandSign'); // ✅
      final headers = await _getHeaders();

      final response = await http
          .post(
            url,
            headers: headers,
            body: jsonEncode({
              'imageBase64': imageBase64,
              'word': word,
              'difficulty': difficulty,
              'userId': userId,
            }),
          )
          .timeout(timeout);

      debugPrint('Base44 Response (recognizeHandSign): ${response.statusCode}'); // ✅

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          final result = HandSignRecognitionResponse.fromJson(data);
          debugPrint( // ✅
              'Hand sign recognition: ${result.recognized ? "CORRECT" : "INCORRECT"} (${result.confidence}%)');
          return result;
        }
      }

      debugPrint('Recognition failed: ${response.body}'); // ✅
      return null;
    } catch (e) {
      debugPrint('Error in recognizeHandSign: $e'); // ✅
      return null;
    }
  }

  /// Save flashcard attempt result
  ///
  /// [userId] - Firebase user ID
  /// [flashcardId] - ID of the flashcard
  /// [word] - The word being practiced
  /// [difficulty] - Difficulty level
  /// [recognized] - Whether the sign was correctly recognized
  /// [confidence] - AI confidence score (0-100)
  /// [timeSpent] - Time spent on this flashcard (seconds)
  /// [imageData] - Optional base64 image for storage
  static Future<bool> saveFlashcardResult({
    required String userId,
    required String flashcardId,
    required String word,
    required String difficulty,
    required bool recognized,
    required int confidence,
    required int timeSpent,
    String? imageData,
  }) async {
    try {
      final url = Uri.parse('$base44Domain/functions/saveFlashcardResult'); // ✅
      final headers = await _getHeaders();

      final response = await http
          .post(
            url,
            headers: headers,
            body: jsonEncode({
              'userId': userId,
              'flashcardId': flashcardId,
              'word': word,
              'difficulty': difficulty,
              'recognized': recognized,
              'confidence': confidence,
              'attemptCount': 1,
              'timeSpent': timeSpent,
              if (imageData != null) 'imageData': imageData,
            }),
          )
          .timeout(timeout);

      debugPrint('Base44 Response (saveFlashcardResult): ${response.statusCode}'); // ✅

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          debugPrint('Flashcard result saved'); // ✅
          return true;
        }
      }

      debugPrint('Failed to save result: ${response.body}'); // ✅
      return false;
    } catch (e) {
      debugPrint('Error in saveFlashcardResult: $e'); // ✅
      return false;
    }
  }

  /// Check connection to Base44
  static Future<bool> checkConnection() async {
    try {
      final url = Uri.parse('$base44Domain/health'); // ✅
      final response = await http.get(url).timeout(const Duration(seconds: 5));
      final isConnected = response.statusCode == 200;
      debugPrint(isConnected ? 'Base44 connected' : 'Base44 unavailable'); // ✅
      return isConnected;
    } catch (e) {
      debugPrint('Base44 connection error: $e'); // ✅
      return false;
    }
  }
}