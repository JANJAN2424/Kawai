import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:kamai/data/app_knowledge_base.dart';
import 'package:kamai/models/chat_message.dart';

class GeminiChatException implements Exception {
  const GeminiChatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class GeminiChatService {
  GeminiChatService({http.Client? client}) : _client = client ?? http.Client();

  static const String _apiKeyFromEnvironment = String.fromEnvironment(
    'GEMINI_API_KEY',
  );
  static const String _modelFromEnvironment = String.fromEnvironment(
    'GEMINI_MODEL',
  );
  static const String _defaultModel = 'gemini-2.5-flash';
  static const String _configAssetPath = 'assets/config/gemini_config.json';
  static const int _maxHistoryMessages = 12;
  static const String configurationHelpText =
      'Gemini is not configured yet. Add your API key to assets/config/gemini_config.json or launch the app with --dart-define=GEMINI_API_KEY=your_key.';

  final http.Client _client;
  Future<_GeminiRuntimeConfig>? _configFuture;

  Future<bool> hasUsableConfiguration() async {
    final config = await _loadConfig();
    return config.isConfigured;
  }

  Future<String> generateReply({required List<ChatMessage> history}) async {
    final config = await _loadConfig();
    if (!config.isConfigured) {
      throw const GeminiChatException(configurationHelpText);
    }

    final trimmedHistory = history
        .where((message) => message.includeInHistory)
        .toList();

    final recentHistory = trimmedHistory.length > _maxHistoryMessages
        ? trimmedHistory.sublist(trimmedHistory.length - _maxHistoryMessages)
        : trimmedHistory;

    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/${config.model}:generateContent',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': config.apiKey,
            },
            body: jsonEncode({
              'systemInstruction': {
                'role': 'system',
                'parts': [
                  {'text': AppKnowledgeBase.buildSystemInstruction()},
                ],
              },
              'contents': [
                for (final message in recentHistory)
                  {
                    'role': message.isFromUser ? 'user' : 'model',
                    'parts': [
                      {'text': message.text},
                    ],
                  },
              ],
              'generationConfig': {
                'temperature': 0.35,
                'topP': 0.9,
                'maxOutputTokens': 480,
              },
            }),
          )
          .timeout(const Duration(seconds: 30));

      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final error = payload['error'] as Map<String, dynamic>?;
        final message =
            (error?['message'] as String?)?.trim().isNotEmpty == true
            ? (error!['message'] as String).trim()
            : 'Gemini could not process the request right now.';
        throw GeminiChatException(message);
      }

      final promptFeedback = payload['promptFeedback'] as Map<String, dynamic>?;
      final blockReason = promptFeedback?['blockReason'] as String?;
      if (blockReason != null && blockReason.isNotEmpty) {
        throw const GeminiChatException(
          'The message was blocked by Gemini safety filters. Please rephrase your question.',
        );
      }

      final candidates = payload['candidates'] as List<dynamic>? ?? const [];
      if (candidates.isEmpty) {
        throw const GeminiChatException(
          'No response was returned. Please try again.',
        );
      }

      final firstCandidate = candidates.first as Map<String, dynamic>;
      final candidateContent =
          firstCandidate['content'] as Map<String, dynamic>?;
      final parts = candidateContent?['parts'] as List<dynamic>? ?? const [];

      final text = parts
          .map((part) => (part as Map<String, dynamic>)['text'] as String?)
          .whereType<String>()
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .join('\n\n');

      if (text.isEmpty) {
        throw const GeminiChatException(
          'Gemini responded without text output. Please try again.',
        );
      }

      return text;
    } on TimeoutException {
      throw const GeminiChatException(
        'The request took too long. Please check your connection and try again.',
      );
    } on http.ClientException {
      throw const GeminiChatException(
        'A network error occurred while contacting Gemini. Please try again.',
      );
    } on GeminiChatException {
      rethrow;
    } catch (_) {
      throw const GeminiChatException(
        'Something went wrong while getting a reply from Gemini.',
      );
    }
  }

  void dispose() {
    _client.close();
  }

  Future<_GeminiRuntimeConfig> _loadConfig() {
    return _configFuture ??= _resolveConfig();
  }

  Future<_GeminiRuntimeConfig> _resolveConfig() async {
    final assetConfig = await _loadAssetConfig();
    final apiKey =
        _sanitizeApiKey(_apiKeyFromEnvironment) ??
        _sanitizeApiKey(assetConfig['apiKey'] as String?);
    final model =
        _sanitizeModel(_modelFromEnvironment) ??
        _sanitizeModel(assetConfig['model'] as String?) ??
        _defaultModel;

    return _GeminiRuntimeConfig(apiKey: apiKey ?? '', model: model);
  }

  Future<Map<String, dynamic>> _loadAssetConfig() async {
    try {
      final rawConfig = await rootBundle.loadString(_configAssetPath);
      final decoded = jsonDecode(rawConfig);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {
      // Missing or invalid local config should fall back to dart-define.
    }

    return const <String, dynamic>{};
  }

  String? _sanitizeApiKey(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }

    const placeholderValues = {
      'PASTE_YOUR_GEMINI_API_KEY_HERE',
      'YOUR_GEMINI_API_KEY',
      'your_actual_key',
      'your_key',
    };
    if (placeholderValues.contains(trimmed)) {
      return null;
    }

    return trimmed;
  }

  String? _sanitizeModel(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }
}

class _GeminiRuntimeConfig {
  const _GeminiRuntimeConfig({required this.apiKey, required this.model});

  final String apiKey;
  final String model;

  bool get isConfigured => apiKey.isNotEmpty;
}
