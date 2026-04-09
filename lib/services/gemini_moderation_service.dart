import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

enum GeminiModerationDecision { approve, needsReview, block }

class GeminiModerationResult {
  const GeminiModerationResult({
    required this.decision,
    required this.confidence,
    required this.summary,
    required this.categories,
    required this.detectedLanguages,
    required this.rawResponse,
  });

  final GeminiModerationDecision decision;
  final double confidence;
  final String summary;
  final List<String> categories;
  final List<String> detectedLanguages;
  final String rawResponse;

  bool get isApproved => decision == GeminiModerationDecision.approve;
  bool get needsReview => decision == GeminiModerationDecision.needsReview;
  bool get isBlocked => decision == GeminiModerationDecision.block;
}

class GeminiModerationService {
  GeminiModerationService({http.Client? client})
    : _client = client ?? http.Client();

  static const String _moderationApiKeyFromEnvironment = String.fromEnvironment(
    'GEMINI_MODERATION_API_KEY',
  );
  static const String _moderationModelFromEnvironment = String.fromEnvironment(
    'GEMINI_MODERATION_MODEL',
  );
  static const String _apiKeyFromEnvironment = String.fromEnvironment(
    'GEMINI_API_KEY',
  );
  static const String _modelFromEnvironment = String.fromEnvironment(
    'GEMINI_MODEL',
  );
  static const String _defaultModel = 'gemini-2.5-flash';
  static const String _configAssetPath = 'assets/config/gemini_config.json';
  static const int _maxInlineBytes = 18 * 1024 * 1024;

  final http.Client _client;
  Future<_GeminiModerationConfig>? _configFuture;

  Future<bool> hasUsableConfiguration() async =>
      (await _loadConfig()).isConfigured;

  Future<GeminiModerationResult?> tryAnalyzeText({
    required String content,
    required String contentType,
    String? title,
  }) async {
    final config = await _loadConfig();
    if (!config.isConfigured) {
      return null;
    }

    return _sendModerationRequest(
      config: config,
      parts: <Map<String, dynamic>>[
        {
          'text': _buildPrompt(
            contentType: contentType,
            title: title,
            expectsMedia: false,
            content: content,
          ),
        },
      ],
    );
  }

  Future<GeminiModerationResult?> tryAnalyzeMediaFile({
    required File file,
    required String mimeType,
    required String contentType,
    String? title,
  }) async {
    final config = await _loadConfig();
    if (!config.isConfigured) {
      return null;
    }

    final bytes = await file.readAsBytes();
    if (bytes.length > _maxInlineBytes) {
      return const GeminiModerationResult(
        decision: GeminiModerationDecision.needsReview,
        confidence: 0.4,
        summary:
            'The uploaded file is too large for inline Gemini moderation and needs manual review.',
        categories: <String>['manual_review_required'],
        detectedLanguages: <String>[],
        rawResponse: 'file_too_large_for_inline_moderation',
      );
    }

    return _sendModerationRequest(
      config: config,
      parts: <Map<String, dynamic>>[
        {
          'text': _buildPrompt(
            contentType: contentType,
            title: title,
            expectsMedia: true,
          ),
        },
        {
          'inline_data': <String, dynamic>{
            'mime_type': mimeType,
            'data': base64Encode(bytes),
          },
        },
      ],
    );
  }

  void dispose() {
    _client.close();
  }

  Future<GeminiModerationResult> _sendModerationRequest({
    required _GeminiModerationConfig config,
    required List<Map<String, dynamic>> parts,
  }) async {
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/${config.model}:generateContent',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'x-goog-api-key': config.apiKey,
            },
            body: jsonEncode({
              'contents': [
                {'role': 'user', 'parts': parts},
              ],
              'generationConfig': {
                'temperature': 0.1,
                'topP': 0.8,
                'maxOutputTokens': 300,
                'response_mime_type': 'application/json',
                'response_schema': {
                  'type': 'OBJECT',
                  'properties': {
                    'decision': {'type': 'STRING'},
                    'confidence': {'type': 'NUMBER'},
                    'summary': {'type': 'STRING'},
                    'categories': {
                      'type': 'ARRAY',
                      'items': {'type': 'STRING'},
                    },
                    'languages': {
                      'type': 'ARRAY',
                      'items': {'type': 'STRING'},
                    },
                  },
                  'required': const ['decision', 'summary'],
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 45));

      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message =
            (payload['error'] as Map<String, dynamic>?)?['message']
                as String? ??
            'Gemini moderation failed.';
        throw GeminiModerationException(message);
      }

      final text = _extractResponseText(payload);
      if (text.isEmpty) {
        throw const GeminiModerationException(
          'Gemini moderation returned an empty response.',
        );
      }

      return _parseModerationJson(text);
    } on TimeoutException {
      throw const GeminiModerationException(
        'Gemini moderation timed out. Please try again.',
      );
    } on http.ClientException {
      throw const GeminiModerationException(
        'A network error occurred while contacting Gemini moderation.',
      );
    }
  }

  GeminiModerationResult _parseModerationJson(String rawText) {
    final decoded = jsonDecode(rawText);
    if (decoded is! Map<String, dynamic>) {
      throw const GeminiModerationException(
        'Gemini moderation returned an invalid response.',
      );
    }

    final decisionRaw =
        (decoded['decision'] as String?)?.trim().toLowerCase() ??
        'needs_review';
    final decision = switch (decisionRaw) {
      'approve' => GeminiModerationDecision.approve,
      'approved' => GeminiModerationDecision.approve,
      'block' => GeminiModerationDecision.block,
      'blocked' => GeminiModerationDecision.block,
      _ => GeminiModerationDecision.needsReview,
    };

    return GeminiModerationResult(
      decision: decision,
      confidence: (decoded['confidence'] as num?)?.toDouble() ?? 0.5,
      summary: (decoded['summary'] as String?)?.trim() ?? 'Needs review.',
      categories: _parseStringList(decoded['categories']),
      detectedLanguages: _parseStringList(decoded['languages']),
      rawResponse: rawText,
    );
  }

  String _extractResponseText(Map<String, dynamic> payload) {
    final candidates = payload['candidates'] as List<dynamic>? ?? const [];
    if (candidates.isEmpty) {
      return '';
    }

    final content =
        (candidates.first as Map<String, dynamic>)['content']
            as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>? ?? const [];
    return parts
        .map((part) => (part as Map<String, dynamic>)['text'] as String?)
        .whereType<String>()
        .join('\n')
        .trim();
  }

  String _buildPrompt({
    required String contentType,
    required bool expectsMedia,
    String? title,
    String? content,
  }) {
    final descriptor = expectsMedia
        ? 'Analyze the attached $contentType.'
        : 'Analyze this $contentType text.';
    final titleLine = title == null || title.trim().isEmpty
        ? ''
        : 'Content title: ${title.trim()}\n';
    final contentLine = content == null || content.trim().isEmpty
        ? ''
        : 'Text content:\n${content.trim()}\n';

    return '''
You are a moderation system for a sign-language learning app.
$descriptor
$titleLine$contentLine Review for:
- sexual content or exploitation
- violence or threats
- hate, harassment, or bullying
- self-harm references
- dangerous or illegal activity
- abusive, obscene, or misleading hand signs
- spam or scams

Important:
- For media, inspect spoken audio, visible hand gestures, and overall video context.
- Support English, Tagalog, and Bisaya/Cebuano.
- Avoid false positives on normal sign-language education content.
- Only flag hand-sign content when there is clear unsafe context.

Return strict JSON with:
decision: approve | needs_review | block
confidence: number from 0 to 1
summary: short explanation
categories: string array
languages: string array
''';
  }

  Future<_GeminiModerationConfig> _loadConfig() =>
      _configFuture ??= _resolveConfig();

  Future<_GeminiModerationConfig> _resolveConfig() async {
    final assetConfig = await _loadAssetConfig();
    final apiKey =
        _sanitizeApiKey(_moderationApiKeyFromEnvironment) ??
        _sanitizeApiKey(assetConfig['moderationApiKey'] as String?) ??
        _sanitizeApiKey(_apiKeyFromEnvironment) ??
        _sanitizeApiKey(assetConfig['apiKey'] as String?);
    final model =
        _sanitizeModel(_moderationModelFromEnvironment) ??
        _sanitizeModel(assetConfig['moderationModel'] as String?) ??
        _sanitizeModel(_modelFromEnvironment) ??
        _sanitizeModel(assetConfig['model'] as String?) ??
        _defaultModel;

    return _GeminiModerationConfig(apiKey: apiKey ?? '', model: model);
  }

  Future<Map<String, dynamic>> _loadAssetConfig() async {
    try {
      final rawConfig = await rootBundle.loadString(_configAssetPath);
      final decoded = jsonDecode(rawConfig);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // Falls back to dart-define config.
    }

    return const <String, dynamic>{};
  }

  List<String> _parseStringList(Object? value) {
    final items = value as List? ?? const [];
    return items
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  String? _sanitizeApiKey(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }

    const placeholderValues = <String>{
      'PASTE_YOUR_MODERATION_GEMINI_API_KEY_HERE',
      'YOUR_MODERATION_GEMINI_API_KEY',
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

class GeminiModerationException implements Exception {
  const GeminiModerationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _GeminiModerationConfig {
  const _GeminiModerationConfig({required this.apiKey, required this.model});

  final String apiKey;
  final String model;

  bool get isConfigured => apiKey.isNotEmpty;
}
