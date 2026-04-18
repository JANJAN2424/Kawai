import 'package:firebase_storage/firebase_storage.dart';

class VideoCaptionUtils {
  VideoCaptionUtils._();

  static const int maxCaptionLength = 160;
  static const String untitledCaption = 'Untitled sign';
  static const String captionMetadataKey = 'videoCaption';

  static String buildStorageFileName() {
    return 'sign_${DateTime.now().microsecondsSinceEpoch}.mp4';
  }

  static String buildCacheFileName(String fileName) {
    final trimmed = fileName.trim();
    final safe = trimmed.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (safe.isNotEmpty) {
      return safe;
    }

    return 'sign_cache.mp4';
  }

  static String sanitizeInput(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return untitledCaption;
    }

    return normalized;
  }

  static String resolveCaption({
    required String fileName,
    FullMetadata? metadata,
    String? preferredCaption,
  }) {
    final candidates = <String?>[
      preferredCaption,
      metadata?.customMetadata?[captionMetadataKey],
      metadata?.customMetadata?['videoName'],
      _captionFromFileName(fileName),
    ];

    for (final candidate in candidates) {
      final normalized = _normalize(candidate);
      if (normalized != null) {
        return normalized;
      }
    }

    return untitledCaption;
  }

  static String _captionFromFileName(String fileName) {
    final withoutExtension = fileName.toLowerCase().endsWith('.mp4')
        ? fileName.substring(0, fileName.length - 4)
        : fileName;
    final normalized = withoutExtension.replaceAll('_', ' ').trim();
    if (normalized.isEmpty) {
      return untitledCaption;
    }

    return normalized;
  }

  static String? _normalize(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }

    return trimmed;
  }
}
