import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:kamai/services/admin_content_service.dart';
import 'package:kamai/services/gemini_moderation_service.dart';
import 'package:kamai/services/reels_user_notification_service.dart';

class ReelModerationTarget {
  const ReelModerationTarget({required this.ownerUid, required this.fileName});

  final String ownerUid;
  final String fileName;

  String get docId => ReelsModerationService.reelDocId(ownerUid, fileName);
}

class ReelModerationRecord {
  const ReelModerationRecord({
    required this.docId,
    required this.visibilityStatus,
    required this.moderationStatus,
    required this.aiReviewPending,
    required this.rawData,
  });

  final String docId;
  final String visibilityStatus;
  final String moderationStatus;
  final bool aiReviewPending;
  final Map<String, dynamic> rawData;

  factory ReelModerationRecord.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();
    return ReelModerationRecord(
      docId: snapshot.id,
      visibilityStatus:
          (data['visibilityStatus'] as String?)?.trim().toLowerCase() ??
          'public',
      moderationStatus:
          (data['moderationStatus'] as String?)?.trim().toLowerCase() ??
          'approved',
      aiReviewPending: data['aiReviewPending'] == true,
      rawData: data,
    );
  }

  bool get isPublicVisible =>
      visibilityStatus != 'hidden' &&
      !ReelsModerationService._hiddenReelStatuses.contains(moderationStatus);
}

class ReelsCommentModerationResult {
  const ReelsCommentModerationResult({
    required this.isAllowed,
    required this.sanitizedText,
    required this.feedbackMessage,
    this.matchedRules = const <String>[],
  });

  final bool isAllowed;
  final String sanitizedText;
  final String feedbackMessage;
  final List<String> matchedRules;
}

class ReelModerationReviewResult {
  const ReelModerationReviewResult({
    required this.isVisible,
    required this.feedbackMessage,
  });

  final bool isVisible;
  final String feedbackMessage;
}

class CommentSubmissionModerationDecision {
  const CommentSubmissionModerationDecision({
    required this.sanitizedText,
    required this.visibilityStatus,
    required this.moderationStatus,
    required this.moderationReasons,
    required this.feedbackMessage,
    required this.shouldPublishPublicly,
    required this.shouldQueueForReview,
    required this.aiDecision,
    required this.aiSummary,
  });

  final String sanitizedText;
  final String visibilityStatus;
  final String moderationStatus;
  final List<String> moderationReasons;
  final String feedbackMessage;
  final bool shouldPublishPublicly;
  final bool shouldQueueForReview;
  final String aiDecision;
  final String aiSummary;
}

class ReelsCommentModerationException implements Exception {
  const ReelsCommentModerationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ReelsModerationService {
  ReelsModerationService._();

  static const int maxCommentLength = 240;
  static const int _whereInChunkSize = 10;
  static const Set<String> _hiddenReelStatuses = <String>{
    'blocked',
    'rejected',
    'removed',
  };
  static const Set<String> _hiddenCommentStatuses = <String>{
    'blocked',
    'removed',
    'hidden',
    'needs_review',
  };

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _urlPattern = RegExp(
    r'(https?:\/\/|www\.|bit\.ly|tinyurl\.com)',
    caseSensitive: false,
  );
  static final RegExp _phonePattern = RegExp(
    r'(?:\+?\d[\d\s().-]{7,}\d)',
    caseSensitive: false,
  );
  static final RegExp _characterFloodPattern = RegExp(r'(.)\1{6,}');
  static final RegExp _repeatedWordPattern = RegExp(
    r'\b(\w+)(?:\s+\1){4,}\b',
    caseSensitive: false,
  );
  static final List<_ModerationRule> _blockedCommentRules = <_ModerationRule>[
    _ModerationRule(
      reason: 'explicit sexual language',
      pattern: RegExp(
        r'\b(?:porn|porno|nudes?|naked|sex(?:y|ual)?|blowjob|handjob)\b',
        caseSensitive: false,
      ),
    ),
    _ModerationRule(
      reason: 'violent threats',
      pattern: RegExp(
        r'\b(?:kill yourself|kys|i will kill you|rape|rapist)\b',
        caseSensitive: false,
      ),
    ),
    _ModerationRule(
      reason: 'severe profanity',
      pattern: RegExp(
        r'\b(?:fuck(?:ing)?|motherfucker|bitch|slut|whore)\b',
        caseSensitive: false,
      ),
    ),
  ];

  static String reelDocId(String ownerUid, String fileName) {
    final raw = '${ownerUid}_$fileName';
    return raw.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  }

  static DocumentReference<Map<String, dynamic>> reelRef(
    String ownerUid,
    String fileName,
  ) {
    return _firestore
        .collection('reels_meta')
        .doc(reelDocId(ownerUid, fileName));
  }

  static Future<void> registerUploadedReel({
    required String ownerUid,
    required String fileName,
    required String videoName,
  }) async {
    final timestamp = FieldValue.serverTimestamp();
    await reelRef(ownerUid, fileName).set({
      'ownerUid': ownerUid,
      'fileName': fileName,
      'videoName': videoName,
      'contentType': 'video',
      'visibilityStatus': 'public',
      'moderationStatus': 'pending_ai_review',
      'moderationStage': 'client_submission',
      'moderationSource': 'local_policy_bootstrap',
      'moderationSummary':
          'Uploaded successfully. Gemini review is running in the background.',
      'moderationReasons': const <String>[],
      'aiReviewPending': true,
      'updatedAt': timestamp,
      'moderationUpdatedAt': timestamp,
      'submittedAt': timestamp,
    }, SetOptions(merge: true));
  }

  static Future<ReelModerationReviewResult> reviewUploadedVideo({
    required File file,
    required String ownerUid,
    required String fileName,
    required String videoName,
  }) async {
    final ref = reelRef(ownerUid, fileName);
    final aiService = GeminiModerationService();
    GeminiModerationResult? aiResult;

    try {
      aiResult = await aiService.tryAnalyzeMediaFile(
        file: file,
        mimeType: 'video/mp4',
        contentType: 'video',
        title: videoName,
      );
    } catch (error) {
      debugPrint(
        'Gemini video moderation failed for $ownerUid/$fileName: $error',
      );
    } finally {
      aiService.dispose();
    }

    if (aiResult == null) {
      await ref.set({
        'visibilityStatus': 'public',
        'moderationStatus': 'needs_review',
        'aiReviewPending': false,
        'moderationStage': 'manual_review_required',
        'moderationSource': 'gemini_unavailable',
        'moderationSummary':
            'Gemini moderation is unavailable, so the reel was published and sent for admin review.',
        'updatedAt': FieldValue.serverTimestamp(),
        'moderationUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await AdminContentService.createReviewAlert(
        contentType: 'video',
        title: videoName,
        message:
            'A new reel is live, but Gemini moderation was unavailable and needs admin review.',
        sourcePath: ref.path,
        ownerUid: ownerUid,
        aiDecision: 'needs_review',
        aiSummary:
            'Gemini moderation is unavailable, so the reel is live until an admin reviews it.',
        categories: const <String>['manual_review_required'],
        metadata: <String, dynamic>{
          'fileName': fileName,
          'videoName': videoName,
        },
      );
      return const ReelModerationReviewResult(
        isVisible: true,
        feedbackMessage:
            'Uploaded successfully. Your reel is live while admins verify it manually.',
      );
    }

    if (aiResult.isApproved) {
      await ref.set({
        'visibilityStatus': 'public',
        'moderationStatus': 'approved',
        'aiReviewPending': false,
        'moderationStage': 'gemini_auto_approved',
        'moderationSource': 'gemini',
        'moderationSummary': aiResult.summary,
        'moderationReasons': aiResult.categories,
        'moderationConfidence': aiResult.confidence,
        'detectedLanguages': aiResult.detectedLanguages,
        'updatedAt': FieldValue.serverTimestamp(),
        'moderationUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return const ReelModerationReviewResult(
        isVisible: true,
        feedbackMessage: 'Uploaded successfully. Your reel is now live.',
      );
    }

    final shouldHideReel = aiResult.isBlocked;
    await ref.set({
      'visibilityStatus': shouldHideReel ? 'hidden' : 'public',
      'moderationStatus': shouldHideReel ? 'blocked' : 'needs_review',
      'aiReviewPending': false,
      'moderationStage': shouldHideReel ? 'gemini_blocked' : 'gemini_flagged',
      'moderationSource': 'gemini',
      'moderationSummary': aiResult.summary,
      'moderationReasons': aiResult.categories,
      'moderationConfidence': aiResult.confidence,
      'detectedLanguages': aiResult.detectedLanguages,
      'updatedAt': FieldValue.serverTimestamp(),
      'moderationUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await ReelsUserNotificationService.addModerationNotification(
      userId: ownerUid,
      contentType: 'video',
      action: 'flagged',
      fileName: fileName,
      videoName: videoName,
      message: shouldHideReel
          ? 'Your reel violates the community guidelines and was hidden for admin review.'
          : 'Your reel may violate the community guidelines and was flagged for admin review.',
    );
    await AdminContentService.createReviewAlert(
      contentType: 'video',
      title: videoName,
      message: shouldHideReel
          ? 'A reel was blocked by Gemini and hidden for review.'
          : 'A reel was flagged by Gemini and needs admin review.',
      sourcePath: ref.path,
      ownerUid: ownerUid,
      aiDecision: aiResult.decision.name,
      aiSummary: aiResult.summary,
      categories: aiResult.categories,
      metadata: <String, dynamic>{
        'fileName': fileName,
        'videoName': videoName,
        'languages': aiResult.detectedLanguages,
      },
    );

    return ReelModerationReviewResult(
      isVisible: !shouldHideReel,
      feedbackMessage: shouldHideReel
          ? 'Uploaded successfully, but your reel was hidden after Gemini flagged it as unsafe.'
          : 'Uploaded successfully. Gemini flagged your reel for admin review, but it remains live unless an admin removes it.',
    );
  }

  static Future<void> deleteReelRecord({
    required String ownerUid,
    required String fileName,
  }) async {
    try {
      await reelRef(ownerUid, fileName).delete();
    } catch (error) {
      debugPrint(
        'Failed to delete moderation record for $ownerUid/$fileName: $error',
      );
    }
  }

  static Future<Map<String, ReelModerationRecord>> loadReelRecords(
    Iterable<ReelModerationTarget> targets,
  ) async {
    final docIds = targets
        .map((target) => target.docId)
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final records = <String, ReelModerationRecord>{};
    if (docIds.isEmpty) {
      return records;
    }

    for (var index = 0; index < docIds.length; index += _whereInChunkSize) {
      final chunk = docIds.sublist(
        index,
        index + _whereInChunkSize > docIds.length
            ? docIds.length
            : index + _whereInChunkSize,
      );
      final snapshot = await _firestore
          .collection('reels_meta')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in snapshot.docs) {
        records[doc.id] = ReelModerationRecord.fromDoc(doc);
      }
    }

    return records;
  }

  static bool isPublicReelVisible(ReelModerationRecord? record) {
    return record?.isPublicVisible ?? true;
  }

  static bool isCommentVisible(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) {
      return true;
    }

    final visibility =
        (data['visibilityStatus'] as String?)?.trim().toLowerCase() ?? 'public';
    final status =
        (data['moderationStatus'] as String?)?.trim().toLowerCase() ??
        'visible';

    return visibility != 'hidden' && !_hiddenCommentStatuses.contains(status);
  }

  static ReelsCommentModerationResult moderateComment(String rawText) {
    final sanitizedText = rawText.replaceAll(_whitespacePattern, ' ').trim();
    if (sanitizedText.isEmpty) {
      return const ReelsCommentModerationResult(
        isAllowed: false,
        sanitizedText: '',
        feedbackMessage: 'Write a comment before posting.',
      );
    }

    if (sanitizedText.length > maxCommentLength) {
      return ReelsCommentModerationResult(
        isAllowed: false,
        sanitizedText: sanitizedText,
        feedbackMessage:
            'Comments must stay under $maxCommentLength characters.',
      );
    }

    if (_urlPattern.hasMatch(sanitizedText) ||
        _phonePattern.hasMatch(sanitizedText)) {
      return const ReelsCommentModerationResult(
        isAllowed: false,
        sanitizedText: '',
        feedbackMessage:
            'Comments with links or contact details are not allowed.',
        matchedRules: <String>['unsafe contact sharing'],
      );
    }

    if (_characterFloodPattern.hasMatch(sanitizedText) ||
        _repeatedWordPattern.hasMatch(sanitizedText)) {
      return const ReelsCommentModerationResult(
        isAllowed: false,
        sanitizedText: '',
        feedbackMessage:
            'That comment looks like spam. Try posting a clearer message.',
        matchedRules: <String>['spam pattern'],
      );
    }

    final normalizedText = _normalizeForMatching(sanitizedText);
    final matchedRules = <String>[];
    for (final rule in _blockedCommentRules) {
      if (rule.pattern.hasMatch(normalizedText)) {
        matchedRules.add(rule.reason);
      }
    }

    if (matchedRules.isNotEmpty) {
      return ReelsCommentModerationResult(
        isAllowed: false,
        sanitizedText: sanitizedText,
        feedbackMessage: 'That comment goes against the community guidelines.',
        matchedRules: matchedRules,
      );
    }

    return ReelsCommentModerationResult(
      isAllowed: true,
      sanitizedText: sanitizedText,
      feedbackMessage: '',
    );
  }

  static Future<CommentSubmissionModerationDecision> evaluateCommentSubmission({
    required String text,
    required String videoName,
  }) async {
    final localModeration = moderateComment(text);
    if (!localModeration.isAllowed) {
      return CommentSubmissionModerationDecision(
        sanitizedText: localModeration.sanitizedText,
        visibilityStatus: 'hidden',
        moderationStatus: 'needs_review',
        moderationReasons: localModeration.matchedRules,
        feedbackMessage:
            'Your comment was sent to admin review before it can appear publicly.',
        shouldPublishPublicly: false,
        shouldQueueForReview: true,
        aiDecision: 'local_policy_flag',
        aiSummary: localModeration.feedbackMessage,
      );
    }

    final aiService = GeminiModerationService();
    GeminiModerationResult? aiResult;
    try {
      aiResult = await aiService.tryAnalyzeText(
        content: localModeration.sanitizedText,
        contentType: 'comment',
        title: videoName,
      );
    } catch (error) {
      debugPrint('Gemini comment moderation failed: $error');
    } finally {
      aiService.dispose();
    }

    if (aiResult == null || aiResult.isApproved) {
      return CommentSubmissionModerationDecision(
        sanitizedText: localModeration.sanitizedText,
        visibilityStatus: 'public',
        moderationStatus: aiResult == null ? 'visible_local_only' : 'approved',
        moderationReasons: aiResult?.categories ?? localModeration.matchedRules,
        feedbackMessage: '',
        shouldPublishPublicly: true,
        shouldQueueForReview: false,
        aiDecision: aiResult?.decision.name ?? 'local_only',
        aiSummary: aiResult?.summary ?? 'Passed local moderation checks.',
      );
    }

    return CommentSubmissionModerationDecision(
      sanitizedText: localModeration.sanitizedText,
      visibilityStatus: 'hidden',
      moderationStatus: 'needs_review',
      moderationReasons: aiResult.categories,
      feedbackMessage:
          'Your comment was sent to admin review before it can appear publicly.',
      shouldPublishPublicly: false,
      shouldQueueForReview: true,
      aiDecision: aiResult.decision.name,
      aiSummary: aiResult.summary,
    );
  }

  static String _normalizeForMatching(String value) {
    const substitutions = <String, String>{
      '@': 'a',
      '0': 'o',
      '1': 'i',
      '3': 'e',
      '4': 'a',
      '5': 's',
      '7': 't',
      '\$': 's',
      '!': 'i',
    };

    final buffer = StringBuffer();
    for (final rune in value.toLowerCase().runes) {
      final character = String.fromCharCode(rune);
      final replacement = substitutions[character];
      if (replacement != null) {
        buffer.write(replacement);
        continue;
      }

      if (RegExp(r'[a-z0-9\s]').hasMatch(character)) {
        buffer.write(character);
      } else {
        buffer.write(' ');
      }
    }

    return buffer.toString().replaceAll(_whitespacePattern, ' ').trim();
  }
}

class _ModerationRule {
  const _ModerationRule({required this.reason, required this.pattern});

  final String reason;
  final RegExp pattern;
}
