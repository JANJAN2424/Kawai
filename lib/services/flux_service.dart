import 'dart:async';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';

/// Service for generating sign language images using Flux API
class FluxService {
  final String apiKey;
  final http.Client _client;
  static const String _baseUrl = 'https://api.bfl.ml/v1';
  static const Duration _requestTimeout = Duration(seconds: 12);
  static const Duration _pollTimeout = Duration(seconds: 8);
  static const int _maxAttempts = 10;
  static const Duration _pollDelay = Duration(seconds: 1);

  FluxService({required this.apiKey, http.Client? client})
      : _client = client ?? http.Client();

  /// Generate an image of a sign language movement based on a text prompt
  /// Returns the image URL or null if generation fails
  Future<String?> generateSignImage(String prompt) async {
    try {
      // Request ID first to track status
      final requestResponse = await _client
          .post(
        Uri.parse('$_baseUrl/flux-pro'),
        headers: {
          'Content-Type': 'application/json',
          'x-key': apiKey,
        },
        body: jsonEncode({
          'prompt': prompt,
          'width': 512,
          'height': 512,
          'num_inference_steps': 20,
          'guidance_scale': 7.5,
        }),
      )
          .timeout(_requestTimeout);

      if (requestResponse.statusCode == 200) {
        final data = jsonDecode(requestResponse.body);
        final requestId = data['id'] ?? data['request_id'];

        if (requestId != null) {
          // Poll for result
          return await _pollForResult(requestId);
        }
      } else if (requestResponse.statusCode == 429) {
        throw Exception('Flux API rate limit exceeded');
      } else {
        throw Exception('Flux API error: ${requestResponse.statusCode}');
      }
    } on TimeoutException {
      debugPrint('Flux request timed out before an image job was created.');
    } on http.ClientException catch (e) {
      debugPrint('Flux client error: $e');
    } catch (e) {
      debugPrint('Error generating sign image with Flux: $e');
    }
    return null;
  }

  /// Poll for the image generation result
  Future<String?> _pollForResult(String requestId) async {
    for (int i = 0; i < _maxAttempts; i++) {
      try {
        final response = await _client
            .get(
          Uri.parse('$_baseUrl/get_result?id=$requestId'),
          headers: {
            'x-key': apiKey,
          },
        )
            .timeout(_pollTimeout);

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);

          // Check if result is ready
          if (data['status'] == 'Ready') {
            final result = data['result'];
            if (result != null && result['sample'] != null) {
              return result['sample']; // Image URL
            }
          } else if (data['status'] == 'Error') {
            throw Exception('Image generation failed: ${data['error']}');
          }

          // Still processing, wait and retry
          await Future.delayed(_pollDelay);
        } else if (response.statusCode == 429) {
          await Future.delayed(_pollDelay);
        } else {
          debugPrint(
            'Flux polling failed for $requestId with status ${response.statusCode}.',
          );
          return null;
        }
      } on TimeoutException {
        debugPrint('Flux polling timed out for request $requestId.');
      } catch (e) {
        debugPrint('Poll error for $requestId: $e');
        return null;
      }
    }

    debugPrint('Flux polling timed out for request $requestId after $_maxAttempts attempts.');
    return null;
  }

  void dispose() {
    _client.close();
  }

  /// Create a detailed prompt for sign language image generation
  static String createSignPrompt(String word, String language, String difficulty) {
    final languageName = language == 'ASL' ? 'American Sign Language' : 'French Sign Language';
    final difficultyDesc = _getDifficultyDescription(difficulty);

    return '''
Generate a high-quality photograph of a person demonstrating the $languageName sign for the word "$word".
The image should show:
- Clear hand shapes and positions
- Body posture and orientation
- Facial expressions if applicable
- Professional studio lighting
- Clean white or neutral background
- Full upper body visible
Difficulty level: $difficultyDesc
Style: Educational, clear, professional demonstration
''';
  }

  static String _getDifficultyDescription(String difficulty) {
    switch (difficulty) {
      case 'easy':
        return 'Simple, single-hand sign, commonly used in everyday communication';
      case 'medium':
        return 'Moderate complexity, may involve both hands or facial expressions';
      case 'hard':
        return 'Complex sign, involves intricate hand movements, orientation changes, or multiple components';
      default:
        return 'General sign language demonstration';
    }
  }
}
