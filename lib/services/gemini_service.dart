import 'dart:math' as std;
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter/foundation.dart';
import 'package:kamai/models/flashcard_models.dart';

/// Gemini Service for handling AI-powered sign language quizzes
class GeminiService {
  late final GenerativeModel _model;
  final String apiKey;

  GeminiService({required this.apiKey}) {
    _model = GenerativeModel(
      model: 'gemini-2.0-flash',
      apiKey: apiKey,
    );
  }

  /// Generate a random sign language quiz using Gemini AI
  Future<SignLanguageQuiz> generateSignLanguageQuiz({
    required String difficulty, // 'easy', 'medium', 'hard'
    String language = 'ASL', // 'ASL' or 'FSL'
  }) async {
    try {
      final prompt = _buildQuizPrompt(difficulty, language);
      
      final content = [
        Content.text(prompt),
      ];

      final response = await _model.generateContent(content);
      
      if (response.text == null || response.text!.isEmpty) {
        throw Exception('Empty response from Gemini API');
      }

      return _parseGeminiResponse(response.text!, difficulty, language);
    } catch (e) {
      debugPrint('Error generating quiz: $e');
      rethrow;
    }
  }

  /// Build the prompt for Gemini to generate a quiz
  String _buildQuizPrompt(String difficulty, String language) {
    final difficultyGuide = _getDifficultyDescription(difficulty);
    
    return '''Generate a $language (${language == 'ASL' ? 'American Sign Language' : 'French Sign Language'}) sign learning quiz in JSON format.

Difficulty: $difficulty - $difficultyGuide

Return ONLY a valid JSON object with this exact structure (no markdown, no extra text):
{
  "signDescription": "Detailed description of how to perform the sign (body position, hand shape, movement, location)",
  "correctWord": "The English word for this sign",
  "correctChoice": "A, B, C, or D",
  "choiceA": "first word option",
  "choiceB": "second word option",
  "choiceC": "third word option",
  "choiceD": "fourth word option"
}

Requirements:
- signDescription must be detailed enough to visualize the sign
- All choices must be valid English words
- Exactly one correct answer
- For harder difficulty, use less common/more complex words
- For easier difficulty, use common everyday words

Return only the JSON object, nothing else.''';
  }

  /// Get description of difficulty level
  String _getDifficultyDescription(String difficulty) {
    switch (difficulty) {
      case 'easy':
        return 'Very common, everyday signs. Simple hand shapes and movements.';
      case 'medium':
        return 'Common but slightly more complex signs. More detailed movements.';
      case 'hard':
        return 'Advanced signs with complex movements or less common vocabulary.';
      default:
        return 'General signs';
    }
  }

  /// Parse Gemini response and create SignLanguageQuiz
  SignLanguageQuiz _parseGeminiResponse(
    String response,
    String difficulty,
    String language,
  ) {
    try {
      // Clean up the response (remove markdown code blocks if present)
      String cleanedResponse = response.trim();
      if (cleanedResponse.startsWith('```json')) {
        cleanedResponse = cleanedResponse.replaceFirst('```json', '').trim();
      }
      if (cleanedResponse.startsWith('```')) {
        cleanedResponse = cleanedResponse.replaceFirst('```', '').trim();
      }
      if (cleanedResponse.endsWith('```')) {
        cleanedResponse = cleanedResponse.substring(0, cleanedResponse.length - 3).trim();
      }

      // Parse JSON
      final Map<String, dynamic> json = _parseJson(cleanedResponse);

      final correctWord = json['correctWord']?.toString() ?? 'UNKNOWN';
      final correctChoice = json['correctChoice']?.toString() ?? 'A';
      
      final choices = <String>[
        json['choiceA']?.toString() ?? '',
        json['choiceB']?.toString() ?? '',
        json['choiceC']?.toString() ?? '',
        json['choiceD']?.toString() ?? '',
      ];

      // Reorder choices to keep them randomized but ensure correct answer position
      final orderedChoices = _reorderChoices(choices, correctChoice);

      return SignLanguageQuiz(
        id: '${DateTime.now().millisecondsSinceEpoch}',
        signDescription: json['signDescription']?.toString() ?? 'Sign description not available',
        correctWord: correctWord,
        choices: orderedChoices,
        difficulty: difficulty,
        language: language,
      );
    } catch (e) {
      debugPrint('Error parsing Gemini response: $e\nResponse: $response');
      rethrow;
    }
  }

  /// Parse JSON string manually to avoid issues with complex structures
  Map<String, dynamic> _parseJson(String jsonString) {
    try {
      // Try to extract JSON-like structure manually if standard parsing fails
      final regex = RegExp(r'"(\w+)"\s*:\s*"([^"]*)"');
      final matches = regex.allMatches(jsonString);
      
      final Map<String, dynamic> result = {};
      for (final match in matches) {
        result[match.group(1)!] = match.group(2);
      }

      if (result.isEmpty) {
        // If regex parsing failed, try a simple split approach
        return _parseJsonSimple(jsonString);
      }

      return result;
    } catch (e) {
      debugPrint('JSON parsing error: $e');
      rethrow;
    }
  }

  /// Simple JSON parser for basic key-value pairs
  Map<String, dynamic> _parseJsonSimple(String jsonString) {
    // Remove curly braces and split by comma
    final content = jsonString.replaceAll('{', '').replaceAll('}', '').trim();
    final pairs = content.split(',');
    
    final Map<String, dynamic> result = {};
    
    for (final pair in pairs) {
      final parts = pair.split(':');
      if (parts.length == 2) {
        final key = parts[0].trim().replaceAll('"', '').trim();
        var value = parts[1].trim().replaceAll('"', '').trim();
        result[key] = value;
      }
    }
    
    return result;
  }

  /// Reorder choices while keeping track of the correct answer
  List<String> _reorderChoices(List<String> choices, String correctChoice) {
    final choiceMap = {
      'A': choices[0],
      'B': choices[1],
      'C': choices[2],
      'D': choices[3],
    };

    final correctAnswer = choiceMap[correctChoice];
    
    // Create a new list of choices without the correct answer
    final otherChoices = choices
        .where((choice) => choice != correctAnswer)
        .toList();

    // Shuffle other choices and insert correct answer at a random position
    otherChoices.shuffle();
    final newChoices = otherChoices;
    final randomIndex = _random.nextInt(4);
    newChoices.insert(randomIndex, correctAnswer ?? choices[0]);

    return newChoices.take(4).toList();
  }

  // Random generator
  final _random = std.Random();
}
