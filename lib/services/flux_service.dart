import 'package:http/http.dart' as http;
import 'dart:convert';

/// Service for generating sign language images using Flux API
class FluxService {
  final String apiKey;
  static const String _baseUrl = 'https://api.bfl.ml/v1';

  FluxService({required this.apiKey});

  /// Generate an image of a sign language movement based on a text prompt
  /// Returns the image URL or null if generation fails
  Future<String?> generateSignImage(String prompt) async {
    try {
      // Request ID first to track status
      final requestResponse = await http.post(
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
      );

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
    } catch (e) {
      print('Error generating sign image with Flux: $e');
    }
    return null;
  }

  /// Poll for the image generation result
  Future<String?> _pollForResult(String requestId) async {
    const maxAttempts = 60; // Max 60 seconds
    const delaySeconds = 1;

    for (int i = 0; i < maxAttempts; i++) {
      try {
        final response = await http.get(
          Uri.parse('$_baseUrl/get_result?id=$requestId'),
          headers: {
            'x-key': apiKey,
          },
        ).timeout(const Duration(seconds: 10));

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
          await Future.delayed(Duration(seconds: delaySeconds));
        } else if (response.statusCode == 429) {
          throw Exception('Rate limited, waiting...');
        }
      } catch (e) {
        print('Poll error: $e');
        // Continue polling
      }
    }

    throw Exception('Image generation timeout');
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
