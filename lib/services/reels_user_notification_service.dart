import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class ReelsUserNotificationService {
  ReelsUserNotificationService._();

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> _notificationsRef(
    String userId,
  ) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('reels_notifications');
  }

  static Future<void> addModerationNotification({
    required String userId,
    required String contentType,
    required String action,
    String? fileName,
    String? videoName,
    String? commentText,
    String? message,
  }) async {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      return;
    }

    try {
      await _notificationsRef(normalizedUserId).add({
        'type': 'moderation',
        'actorUserId': 'system_admin',
        'actorDisplayName': 'KawAI Admin',
        'actorUsername': 'kawai_admin',
        'actorProfileImageUrl': '',
        'ownerUid': normalizedUserId,
        'fileName': fileName?.trim() ?? '',
        'videoName': videoName?.trim() ?? '',
        'commentText': commentText?.trim() ?? '',
        'contentType': contentType.trim().toLowerCase(),
        'moderationAction': action.trim().toLowerCase(),
        'message': message?.trim() ?? '',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      debugPrint(
        'Adding moderation notification failed for $normalizedUserId: $error',
      );
    }
  }
}
