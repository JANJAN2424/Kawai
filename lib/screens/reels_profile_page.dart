import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:kamai/services/admin_content_service.dart';
import 'package:kamai/services/reels_moderation_service.dart';
import 'package:kamai/services/reels_user_notification_service.dart';
import 'package:kamai/services/video_caption_utils.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';

class ReelsUserProfileData {
  const ReelsUserProfileData({
    required this.uid,
    required this.displayName,
    required this.username,
    required this.roleLabel,
    this.profileImageUrl,
  });

  final String uid;
  final String displayName;
  final String username;
  final String roleLabel;
  final String? profileImageUrl;

  String get handle => '@$username';
}

class ReelsSocialState {
  const ReelsSocialState({
    required this.likeCount,
    required this.commentCount,
    required this.isLiked,
  });

  final int likeCount;
  final int commentCount;
  final bool isLiked;
}

class ReelsFollowState {
  const ReelsFollowState({
    required this.followersCount,
    required this.followingCount,
    required this.isFollowing,
  });

  final int followersCount;
  final int followingCount;
  final bool isFollowing;
}

class ReelsProfileVideo {
  ReelsProfileVideo({
    required this.uid,
    required this.displayName,
    required this.username,
    required this.profileImageUrl,
    required this.fileName,
    required this.videoName,
    required this.downloadUrl,
    required this.updatedAt,
    required this.likeCount,
    required this.commentCount,
    required this.isLiked,
  });

  final String uid;
  final String displayName;
  final String username;
  final String? profileImageUrl;
  final String fileName;
  final String videoName;
  final String downloadUrl;
  final DateTime? updatedAt;
  int likeCount;
  int commentCount;
  bool isLiked;
  bool isInitialized = false;
  bool isLikeBusy = false;
  Future<void>? _prepareFuture;
  int _playerGeneration = 0;

  Player? _player;
  VideoController? _videoController;

  bool get hasPlayer => _player != null;
  bool get isPreparing => _prepareFuture != null;
  int get playerGeneration => _playerGeneration;

  Player get player {
    assert(_player != null, 'Call ensurePlayer() before accessing player.');
    return _player!;
  }

  VideoController get videoController {
    assert(
      _videoController != null,
      'Call ensurePlayer() before accessing videoController.',
    );
    return _videoController!;
  }

  void ensurePlayer() {
    if (_player != null) {
      return;
    }
    _playerGeneration++;
    _player = Player();
    _videoController = VideoController(_player!);
    unawaited(_player!.setPlaylistMode(PlaylistMode.single));
  }

  Future<void> prepare(Future<void> Function() loader) {
    if (isInitialized) {
      return Future.value();
    }

    final existing = _prepareFuture;
    if (existing != null) {
      return existing;
    }

    late final Future<void> future;
    future = loader().whenComplete(() {
      if (identical(_prepareFuture, future)) {
        _prepareFuture = null;
      }
    });
    _prepareFuture = future;
    return future;
  }

  void disposePlayer() {
    _playerGeneration++;
    _prepareFuture = null;
    unawaited(_player?.dispose());
    _player = null;
    _videoController = null;
    isInitialized = false;
  }
}

class ReelsComment {
  const ReelsComment({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.username,
    required this.text,
    this.profileImageUrl,
    this.createdAt,
    this.updatedAt,
    this.isEdited = false,
  });

  final String id;
  final String userId;
  final String displayName;
  final String username;
  final String text;
  final String? profileImageUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isEdited;

  factory ReelsComment.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    final createdTimestamp = data['createdAt'];
    final updatedTimestamp = data['editedAt'] ?? data['updatedAt'];
    final createdAt = createdTimestamp is Timestamp
        ? createdTimestamp.toDate()
        : null;
    final updatedAt = updatedTimestamp is Timestamp
        ? updatedTimestamp.toDate()
        : null;
    final rawUsername = (data['username'] as String?)?.trim() ?? 'user';
    final normalizedUsername = rawUsername.startsWith('@')
        ? rawUsername.substring(1)
        : rawUsername;

    return ReelsComment(
      id: snapshot.id,
      userId: (data['userId'] as String?)?.trim() ?? '',
      displayName: (data['displayName'] as String?)?.trim().isNotEmpty == true
          ? (data['displayName'] as String).trim()
          : normalizedUsername,
      username: normalizedUsername,
      text: (data['text'] as String?)?.trim() ?? '',
      profileImageUrl:
          (data['profileImageUrl'] as String?)?.trim().isNotEmpty == true
          ? (data['profileImageUrl'] as String).trim()
          : null,
      createdAt: createdAt,
      updatedAt: updatedAt,
      isEdited: data['isEdited'] == true || updatedAt != null,
    );
  }
}

class ReelsCommentAddResult {
  const ReelsCommentAddResult({
    required this.comment,
    required this.commentCount,
    required this.isPendingReview,
    required this.feedbackMessage,
  });

  final ReelsComment comment;
  final int commentCount;
  final bool isPendingReview;
  final String feedbackMessage;
}

class ReelsCommentUpdateResult {
  const ReelsCommentUpdateResult({
    required this.comment,
    required this.commentCount,
    required this.isPendingReview,
    required this.feedbackMessage,
  });

  final ReelsComment? comment;
  final int commentCount;
  final bool isPendingReview;
  final String feedbackMessage;
}

enum ReelsNotificationType { like, comment, follow, moderation }

enum _CommentAction { edit, delete, report }

enum _ProfileVideoAction { report }

class ReelsUserNotification {
  const ReelsUserNotification({
    required this.id,
    required this.type,
    required this.actorUserId,
    required this.actorDisplayName,
    required this.actorUsername,
    required this.ownerUid,
    required this.isRead,
    this.actorProfileImageUrl,
    this.fileName,
    this.videoName,
    this.commentText,
    this.contentType,
    this.moderationAction,
    this.message,
    this.createdAt,
  });

  final String id;
  final ReelsNotificationType type;
  final String actorUserId;
  final String actorDisplayName;
  final String actorUsername;
  final String ownerUid;
  final bool isRead;
  final String? actorProfileImageUrl;
  final String? fileName;
  final String? videoName;
  final String? commentText;
  final String? contentType;
  final String? moderationAction;
  final String? message;
  final DateTime? createdAt;

  factory ReelsUserNotification.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    final timestamp = data['createdAt'];
    final createdAt = timestamp is Timestamp ? timestamp.toDate() : null;
    final rawType = (data['type'] as String?)?.trim();
    final type = switch (rawType) {
      'follow' => ReelsNotificationType.follow,
      'comment' => ReelsNotificationType.comment,
      'moderation' => ReelsNotificationType.moderation,
      _ => ReelsNotificationType.like,
    };
    final rawUsername = (data['actorUsername'] as String?)?.trim() ?? 'user';
    final normalizedUsername = rawUsername.startsWith('@')
        ? rawUsername.substring(1)
        : rawUsername;
    final actorDisplayName =
        (data['actorDisplayName'] as String?)?.trim().isNotEmpty == true
        ? (data['actorDisplayName'] as String).trim()
        : normalizedUsername;
    final actorProfileImageUrl =
        (data['actorProfileImageUrl'] as String?)?.trim().isNotEmpty == true
        ? (data['actorProfileImageUrl'] as String).trim()
        : null;
    final fileName = (data['fileName'] as String?)?.trim();
    final videoName = (data['videoName'] as String?)?.trim();
    final commentText = (data['commentText'] as String?)?.trim();
    final contentType = (data['contentType'] as String?)?.trim();
    final moderationAction = (data['moderationAction'] as String?)?.trim();
    final message = (data['message'] as String?)?.trim();

    return ReelsUserNotification(
      id: snapshot.id,
      type: type,
      actorUserId: (data['actorUserId'] as String?)?.trim() ?? '',
      actorDisplayName: actorDisplayName,
      actorUsername: normalizedUsername,
      ownerUid: (data['ownerUid'] as String?)?.trim() ?? '',
      isRead: data['isRead'] == true,
      actorProfileImageUrl: actorProfileImageUrl,
      fileName: fileName != null && fileName.isNotEmpty ? fileName : null,
      videoName: videoName != null && videoName.isNotEmpty ? videoName : null,
      commentText: commentText != null && commentText.isNotEmpty
          ? commentText
          : null,
      contentType: contentType != null && contentType.isNotEmpty
          ? contentType
          : null,
      moderationAction: moderationAction != null && moderationAction.isNotEmpty
          ? moderationAction
          : null,
      message: message != null && message.isNotEmpty ? message : null,
      createdAt: createdAt,
    );
  }
}

class ReelsSocialService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  static String _fallbackLabel(String uid) =>
      uid.substring(0, uid.length.clamp(0, 8));

  static String _sanitizeUsername(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return 'user';
    }
    return trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
  }

  static String? _emailUsername(String? email) {
    final trimmed = email?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed.split('@').first.trim();
  }

  static String _resolveDisplayName(
    Map<String, dynamic>? data,
    String uid, {
    String? fallbackDisplayName,
    String? fallbackUsername,
  }) {
    final name = (data?['name'] as String?)?.trim();
    if (name != null && name.isNotEmpty) {
      return name;
    }

    final displayName = (data?['displayName'] as String?)?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }

    final fallbackName = fallbackDisplayName?.trim();
    if (fallbackName != null && fallbackName.isNotEmpty) {
      return fallbackName;
    }

    return _resolveUsername(
      data,
      uid,
      fallbackDisplayName: fallbackDisplayName,
      fallbackUsername: fallbackUsername,
    );
  }

  static String _resolveUsername(
    Map<String, dynamic>? data,
    String uid, {
    String? fallbackDisplayName,
    String? fallbackUsername,
  }) {
    final username = (data?['username'] as String?)?.trim();
    if (username != null && username.isNotEmpty) {
      return _sanitizeUsername(username);
    }

    final fallbackUser = fallbackUsername?.trim();
    if (fallbackUser != null && fallbackUser.isNotEmpty) {
      return _sanitizeUsername(fallbackUser);
    }

    final fallbackName = fallbackDisplayName?.trim();
    if (fallbackName != null && fallbackName.isNotEmpty) {
      return _sanitizeUsername(fallbackName.replaceAll(' ', '_').toLowerCase());
    }

    return _fallbackLabel(uid).toLowerCase();
  }

  static String _resolveRole(Map<String, dynamic>? data) {
    final userTypes = data?['userTypes'];
    if (userTypes is Iterable) {
      for (final item in userTypes) {
        final label = item?.toString().trim() ?? '';
        if (label.isNotEmpty) {
          return label;
        }
      }
    }

    final userType = (data?['userType'] as String?)?.trim();
    if (userType != null && userType.isNotEmpty) {
      return userType;
    }

    return 'KamAI User';
  }

  static String? _resolveProfileImage(
    Map<String, dynamic>? data, {
    String? fallbackProfileImageUrl,
  }) {
    final profileImageUrl = (data?['profileImageUrl'] as String?)?.trim();
    if (profileImageUrl != null && profileImageUrl.isNotEmpty) {
      return profileImageUrl;
    }

    final photoUrl = (data?['photoURL'] as String?)?.trim();
    if (photoUrl != null && photoUrl.isNotEmpty) {
      return photoUrl;
    }

    final fallback = fallbackProfileImageUrl?.trim();
    if (fallback != null && fallback.isNotEmpty) {
      return fallback;
    }

    return null;
  }

  static String _reelDocId(String ownerUid, String fileName) {
    final raw = '${ownerUid}_$fileName';
    return raw.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  }

  static DocumentReference<Map<String, dynamic>> _reelRef(
    String ownerUid,
    String fileName,
  ) {
    return _firestore
        .collection('reels_meta')
        .doc(_reelDocId(ownerUid, fileName));
  }

  static CollectionReference<Map<String, dynamic>> _notificationsRef(
    String userId,
  ) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('reels_notifications');
  }

  static String _likeNotificationId({
    required String actorUserId,
    required String ownerUid,
    required String fileName,
  }) {
    final raw = 'like_${_reelDocId(ownerUid, fileName)}_$actorUserId';
    return raw.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  }

  static String _followNotificationId(String actorUserId) {
    final raw = 'follow_$actorUserId';
    return raw.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  }

  static Map<String, dynamic> _notificationPayload({
    required ReelsNotificationType type,
    required ReelsUserProfileData actorProfile,
    required String ownerUid,
    String? fileName,
    String? videoName,
    String? commentText,
    String? commentId,
  }) {
    return <String, dynamic>{
      'type': type.name,
      'actorUserId': actorProfile.uid,
      'actorDisplayName': actorProfile.displayName,
      'actorUsername': actorProfile.username,
      'actorProfileImageUrl': actorProfile.profileImageUrl ?? '',
      'ownerUid': ownerUid,
      'fileName': fileName ?? '',
      'videoName': videoName ?? '',
      'commentText': commentText ?? '',
      'commentId': commentId ?? '',
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  static Future<void> _upsertNotification({
    required String ownerUid,
    required String notificationId,
    required ReelsNotificationType type,
    required ReelsUserProfileData actorProfile,
    String? fileName,
    String? videoName,
    String? commentText,
    String? commentId,
  }) async {
    if (ownerUid == actorProfile.uid) {
      return;
    }

    try {
      await _notificationsRef(ownerUid)
          .doc(notificationId)
          .set(
            _notificationPayload(
              type: type,
              actorProfile: actorProfile,
              ownerUid: ownerUid,
              fileName: fileName,
              videoName: videoName,
              commentText: commentText,
              commentId: commentId,
            ),
            SetOptions(merge: true),
          );
    } catch (e) {
      debugPrint(
        'Upserting notification failed for $ownerUid/$notificationId: $e',
      );
    }
  }

  static Future<void> _addNotification({
    required String ownerUid,
    required ReelsNotificationType type,
    required ReelsUserProfileData actorProfile,
    String? fileName,
    String? videoName,
    String? commentText,
    String? commentId,
  }) async {
    if (ownerUid == actorProfile.uid) {
      return;
    }

    try {
      await _notificationsRef(ownerUid).add(
        _notificationPayload(
          type: type,
          actorProfile: actorProfile,
          ownerUid: ownerUid,
          fileName: fileName,
          videoName: videoName,
          commentText: commentText,
          commentId: commentId,
        ),
      );
    } catch (e) {
      debugPrint('Adding notification failed for $ownerUid: $e');
    }
  }

  static Future<void> _deleteNotification({
    required String ownerUid,
    required String notificationId,
  }) async {
    try {
      await _notificationsRef(ownerUid).doc(notificationId).delete();
    } catch (e) {
      debugPrint(
        'Deleting notification failed for $ownerUid/$notificationId: $e',
      );
    }
  }

  static Future<void> _deleteDocsInCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    while (true) {
      final snapshot = await collection.limit(400).get();
      if (snapshot.docs.isEmpty) {
        return;
      }

      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  static Future<void> _deleteNotificationsForReel({
    required String ownerUid,
    required String fileName,
  }) async {
    try {
      final snapshot = await _notificationsRef(
        ownerUid,
      ).where('fileName', isEqualTo: fileName).get();
      if (snapshot.docs.isEmpty) {
        return;
      }

      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      debugPrint(
        'Deleting reel notifications failed for $ownerUid/$fileName: $e',
      );
    }
  }

  static Future<void> _deleteCommentNotificationsForComment({
    required String ownerUid,
    required String fileName,
    required String commentId,
    required String actorUserId,
    String? previousText,
  }) async {
    try {
      final snapshot = await _notificationsRef(ownerUid)
          .where('type', isEqualTo: ReelsNotificationType.comment.name)
          .where('fileName', isEqualTo: fileName)
          .get();
      if (snapshot.docs.isEmpty) {
        return;
      }

      final normalizedPreviousText = previousText?.trim();
      final matchingDocs = snapshot.docs
          .where((doc) {
            final data = doc.data();
            final storedCommentId = (data['commentId'] as String?)?.trim();
            if (storedCommentId != null && storedCommentId.isNotEmpty) {
              return storedCommentId == commentId;
            }

            final storedActorUserId = (data['actorUserId'] as String?)?.trim();
            if (storedActorUserId != actorUserId) {
              return false;
            }

            final storedCommentText = (data['commentText'] as String?)?.trim();
            return normalizedPreviousText != null &&
                normalizedPreviousText.isNotEmpty &&
                storedCommentText == normalizedPreviousText;
          })
          .toList(growable: false);

      if (matchingDocs.isEmpty) {
        return;
      }

      final batch = _firestore.batch();
      for (final doc in matchingDocs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      debugPrint(
        'Deleting comment notifications failed for $ownerUid/$fileName/$commentId: $e',
      );
    }
  }

  static Future<void> _updateCommentNotificationsForComment({
    required String ownerUid,
    required String fileName,
    required String commentId,
    required String actorUserId,
    required String newCommentText,
    String? previousText,
  }) async {
    try {
      final snapshot = await _notificationsRef(ownerUid)
          .where('type', isEqualTo: ReelsNotificationType.comment.name)
          .where('fileName', isEqualTo: fileName)
          .get();
      if (snapshot.docs.isEmpty) {
        return;
      }

      final normalizedPreviousText = previousText?.trim();
      final matchingDocs = snapshot.docs
          .where((doc) {
            final data = doc.data();
            final storedCommentId = (data['commentId'] as String?)?.trim();
            if (storedCommentId != null && storedCommentId.isNotEmpty) {
              return storedCommentId == commentId;
            }

            final storedActorUserId = (data['actorUserId'] as String?)?.trim();
            if (storedActorUserId != actorUserId) {
              return false;
            }

            final storedCommentText = (data['commentText'] as String?)?.trim();
            return normalizedPreviousText != null &&
                normalizedPreviousText.isNotEmpty &&
                storedCommentText == normalizedPreviousText;
          })
          .toList(growable: false);

      if (matchingDocs.isEmpty) {
        return;
      }

      final batch = _firestore.batch();
      for (final doc in matchingDocs) {
        batch.update(doc.reference, {
          'commentText': newCommentText,
          'commentId': commentId,
        });
      }
      await batch.commit();
    } catch (e) {
      debugPrint(
        'Updating comment notifications failed for $ownerUid/$fileName/$commentId: $e',
      );
    }
  }

  static Stream<List<ReelsUserNotification>> notificationsStream({
    required String userId,
  }) {
    return _notificationsRef(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map(ReelsUserNotification.fromDoc).toList(),
        );
  }

  static Stream<int> unreadNotificationCountStream({required String userId}) {
    return _notificationsRef(userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  static Future<void> markAllNotificationsRead({required String userId}) async {
    try {
      final unreadSnapshot = await _notificationsRef(
        userId,
      ).where('isRead', isEqualTo: false).get();
      if (unreadSnapshot.docs.isEmpty) {
        return;
      }

      final batch = _firestore.batch();
      for (final doc in unreadSnapshot.docs) {
        batch.update(doc.reference, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    } catch (e) {
      debugPrint('Marking notifications as read failed for $userId: $e');
    }
  }

  static Future<ReelsUserProfileData> loadUserProfile({
    required String uid,
    String? fallbackDisplayName,
    String? fallbackUsername,
    String? fallbackProfileImageUrl,
    String? fallbackRoleLabel,
  }) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final data = doc.data();
      final resolvedRole = _resolveRole(data);
      return ReelsUserProfileData(
        uid: uid,
        displayName: _resolveDisplayName(
          data,
          uid,
          fallbackDisplayName: fallbackDisplayName,
          fallbackUsername: fallbackUsername,
        ),
        username: _resolveUsername(
          data,
          uid,
          fallbackDisplayName: fallbackDisplayName,
          fallbackUsername: fallbackUsername,
        ),
        roleLabel:
            resolvedRole == 'KamAI User' &&
                fallbackRoleLabel?.trim().isNotEmpty == true
            ? fallbackRoleLabel!.trim()
            : resolvedRole,
        profileImageUrl: _resolveProfileImage(
          data,
          fallbackProfileImageUrl: fallbackProfileImageUrl,
        ),
      );
    } catch (e) {
      debugPrint('Reels profile load failed for $uid: $e');
      final fallbackName = fallbackDisplayName?.trim().isNotEmpty == true
          ? fallbackDisplayName!.trim()
          : fallbackUsername?.trim().isNotEmpty == true
          ? _sanitizeUsername(fallbackUsername!)
          : _fallbackLabel(uid);
      return ReelsUserProfileData(
        uid: uid,
        displayName: fallbackName,
        username: _resolveUsername(
          null,
          uid,
          fallbackDisplayName: fallbackDisplayName,
          fallbackUsername: fallbackUsername,
        ),
        roleLabel: fallbackRoleLabel?.trim().isNotEmpty == true
            ? fallbackRoleLabel!.trim()
            : 'KamAI User',
        profileImageUrl: fallbackProfileImageUrl,
      );
    }
  }

  static Future<ReelsSocialState> loadReelSocialState({
    required String ownerUid,
    required String fileName,
    String? currentUserId,
  }) async {
    try {
      final reelRef = _reelRef(ownerUid, fileName);
      final reelSnap = await reelRef.get();
      final likeCount = (reelSnap.data()?['likeCount'] as num?)?.toInt() ?? 0;
      final commentCount =
          (reelSnap.data()?['commentCount'] as num?)?.toInt() ?? 0;

      bool isLiked = false;
      if (currentUserId != null && currentUserId.isNotEmpty) {
        final likeSnap = await reelRef
            .collection('likes')
            .doc(currentUserId)
            .get();
        isLiked = likeSnap.exists;
      }

      return ReelsSocialState(
        likeCount: likeCount,
        commentCount: commentCount,
        isLiked: isLiked,
      );
    } catch (e) {
      debugPrint('Reels social state load failed for $ownerUid/$fileName: $e');
      return const ReelsSocialState(
        likeCount: 0,
        commentCount: 0,
        isLiked: false,
      );
    }
  }

  static Future<ReelsSocialState> toggleLike({
    required String ownerUid,
    required String fileName,
    required String currentUserId,
    required String videoName,
  }) async {
    final reelRef = _reelRef(ownerUid, fileName);
    final likeRef = reelRef.collection('likes').doc(currentUserId);
    var isNowLiked = false;

    await _firestore.runTransaction((transaction) async {
      final reelSnap = await transaction.get(reelRef);
      final likeSnap = await transaction.get(likeRef);
      final currentLikeCount =
          (reelSnap.data()?['likeCount'] as num?)?.toInt() ?? 0;

      final payload = <String, dynamic>{
        'ownerUid': ownerUid,
        'fileName': fileName,
        'videoName': videoName,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (likeSnap.exists) {
        transaction.delete(likeRef);
        transaction.set(reelRef, {
          ...payload,
          'likeCount': currentLikeCount > 0 ? currentLikeCount - 1 : 0,
        }, SetOptions(merge: true));
      } else {
        isNowLiked = true;
        transaction.set(likeRef, {
          'userId': currentUserId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        transaction.set(reelRef, {
          ...payload,
          'likeCount': currentLikeCount + 1,
        }, SetOptions(merge: true));
      }
    });

    if (ownerUid != currentUserId) {
      if (isNowLiked) {
        final currentUser = FirebaseAuth.instance.currentUser;
        final actorProfile = await loadUserProfile(
          uid: currentUserId,
          fallbackDisplayName: currentUser?.displayName,
          fallbackUsername: _emailUsername(currentUser?.email),
          fallbackProfileImageUrl: currentUser?.photoURL,
        );
        await _upsertNotification(
          ownerUid: ownerUid,
          notificationId: _likeNotificationId(
            actorUserId: currentUserId,
            ownerUid: ownerUid,
            fileName: fileName,
          ),
          type: ReelsNotificationType.like,
          actorProfile: actorProfile,
          fileName: fileName,
          videoName: videoName,
        );
      } else {
        await _deleteNotification(
          ownerUid: ownerUid,
          notificationId: _likeNotificationId(
            actorUserId: currentUserId,
            ownerUid: ownerUid,
            fileName: fileName,
          ),
        );
      }
    }

    return loadReelSocialState(
      ownerUid: ownerUid,
      fileName: fileName,
      currentUserId: currentUserId,
    );
  }

  static Future<ReelsFollowState> loadFollowState({
    required String userId,
    String? currentUserId,
  }) async {
    try {
      final userRef = _firestore.collection('users').doc(userId);
      final results = await Future.wait([
        userRef.collection('followers').get(),
        userRef.collection('following').get(),
      ]);

      bool isFollowing = false;
      if (currentUserId != null &&
          currentUserId.isNotEmpty &&
          currentUserId != userId) {
        final followingDoc = await _firestore
            .collection('users')
            .doc(currentUserId)
            .collection('following')
            .doc(userId)
            .get();
        isFollowing = followingDoc.exists;
      }

      return ReelsFollowState(
        followersCount: (results[0]).docs.length,
        followingCount: (results[1]).docs.length,
        isFollowing: isFollowing,
      );
    } catch (e) {
      debugPrint('Follow state load failed for $userId: $e');
      return const ReelsFollowState(
        followersCount: 0,
        followingCount: 0,
        isFollowing: false,
      );
    }
  }

  static Future<Set<String>> loadFollowingUserIds({
    required String currentUserId,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(currentUserId)
          .collection('following')
          .get();

      return snapshot.docs
          .map((doc) => doc.id.trim())
          .where((userId) => userId.isNotEmpty)
          .toSet();
    } catch (e) {
      debugPrint('Following user IDs load failed for $currentUserId: $e');
      return <String>{};
    }
  }

  static Future<ReelsFollowState> toggleFollow({
    required String userId,
    required String currentUserId,
  }) async {
    if (userId == currentUserId) {
      return loadFollowState(userId: userId, currentUserId: currentUserId);
    }

    final currentFollowingRef = _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('following')
        .doc(userId);
    final targetFollowerRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('followers')
        .doc(currentUserId);
    var isNowFollowing = false;

    await _firestore.runTransaction((transaction) async {
      final followingSnap = await transaction.get(currentFollowingRef);
      if (followingSnap.exists) {
        transaction.delete(currentFollowingRef);
        transaction.delete(targetFollowerRef);
      } else {
        isNowFollowing = true;
        final timestamp = FieldValue.serverTimestamp();
        transaction.set(currentFollowingRef, {
          'userId': userId,
          'createdAt': timestamp,
        });
        transaction.set(targetFollowerRef, {
          'userId': currentUserId,
          'createdAt': timestamp,
        });
      }
    });

    if (isNowFollowing) {
      final currentUser = FirebaseAuth.instance.currentUser;
      final actorProfile = await loadUserProfile(
        uid: currentUserId,
        fallbackDisplayName: currentUser?.displayName,
        fallbackUsername: _emailUsername(currentUser?.email),
        fallbackProfileImageUrl: currentUser?.photoURL,
      );
      await _upsertNotification(
        ownerUid: userId,
        notificationId: _followNotificationId(currentUserId),
        type: ReelsNotificationType.follow,
        actorProfile: actorProfile,
      );
    } else {
      await _deleteNotification(
        ownerUid: userId,
        notificationId: _followNotificationId(currentUserId),
      );
    }

    return loadFollowState(userId: userId, currentUserId: currentUserId);
  }

  static Future<List<ReelsProfileVideo>> loadVideosForUser({
    required ReelsUserProfileData profile,
    String? currentUserId,
  }) async {
    try {
      final result = await _storage
          .ref()
          .child('Recorded')
          .child(profile.uid)
          .listAll();
      final moderationRecords = await ReelsModerationService.loadReelRecords(
        result.items.map(
          (video) =>
              ReelModerationTarget(ownerUid: profile.uid, fileName: video.name),
        ),
      );
      final visibleVideos = result.items
          .where((video) {
            final record =
                moderationRecords[ReelsModerationService.reelDocId(
                  profile.uid,
                  video.name,
                )];
            return ReelsModerationService.isPublicReelVisible(record);
          })
          .toList(growable: false);
      final loaded = await Future.wait(
        visibleVideos.map((video) async {
          try {
            final record =
                moderationRecords[ReelsModerationService.reelDocId(
                  profile.uid,
                  video.name,
                )];
            final values = await Future.wait([
              video.getDownloadURL(),
              video.getMetadata(),
              loadReelSocialState(
                ownerUid: profile.uid,
                fileName: video.name,
                currentUserId: currentUserId,
              ),
            ]);

            final downloadUrl = values[0] as String;
            final metadata = values[1] as FullMetadata;
            final socialState = values[2] as ReelsSocialState;
            final preferredCaption = record?.rawData['videoName'];

            return ReelsProfileVideo(
              uid: profile.uid,
              displayName: profile.displayName,
              username: profile.username,
              profileImageUrl: profile.profileImageUrl,
              fileName: video.name,
              videoName: VideoCaptionUtils.resolveCaption(
                fileName: video.name,
                metadata: metadata,
                preferredCaption: preferredCaption is String
                    ? preferredCaption
                    : null,
              ),
              downloadUrl: downloadUrl,
              updatedAt: metadata.updated,
              likeCount: socialState.likeCount,
              commentCount: socialState.commentCount,
              isLiked: socialState.isLiked,
            );
          } catch (e) {
            debugPrint('Profile video load failed for ${video.name}: $e');
            return null;
          }
        }),
      );

      final videos = loaded.whereType<ReelsProfileVideo>().toList()
        ..sort(
          (a, b) => (b.updatedAt ?? DateTime(0)).compareTo(
            a.updatedAt ?? DateTime(0),
          ),
        );
      return videos;
    } catch (e) {
      debugPrint('User videos load failed for ${profile.uid}: $e');
      return <ReelsProfileVideo>[];
    }
  }

  static Future<List<ReelsComment>> loadComments({
    required String ownerUid,
    required String fileName,
  }) async {
    try {
      final snapshot = await _reelRef(
        ownerUid,
        fileName,
      ).collection('comments').orderBy('createdAt', descending: true).get();
      return snapshot.docs
          .where((doc) => ReelsModerationService.isCommentVisible(doc.data()))
          .map(ReelsComment.fromDoc)
          .toList();
    } catch (e) {
      debugPrint('Comments load failed for $ownerUid/$fileName: $e');
      return <ReelsComment>[];
    }
  }

  static Future<ReelsCommentAddResult> addComment({
    required String ownerUid,
    required String fileName,
    required String videoName,
    required String currentUserId,
    required String text,
    String? fallbackDisplayName,
    String? fallbackUsername,
    String? fallbackProfileImageUrl,
  }) async {
    final moderation = await ReelsModerationService.evaluateCommentSubmission(
      text: text,
      videoName: videoName,
    );

    final trimmedText = moderation.sanitizedText;
    if (trimmedText.isEmpty) {
      throw ReelsCommentModerationException(
        moderation.feedbackMessage.isNotEmpty
            ? moderation.feedbackMessage
            : 'Comment cannot be empty.',
      );
    }

    final profile = await loadUserProfile(
      uid: currentUserId,
      fallbackDisplayName: fallbackDisplayName,
      fallbackUsername: fallbackUsername,
      fallbackProfileImageUrl: fallbackProfileImageUrl,
    );

    final reelRef = _reelRef(ownerUid, fileName);
    final commentRef = reelRef.collection('comments').doc();
    late final int nextCommentCount;

    await _firestore.runTransaction((transaction) async {
      final reelSnap = await transaction.get(reelRef);
      final currentCommentCount =
          (reelSnap.data()?['commentCount'] as num?)?.toInt() ?? 0;
      nextCommentCount = moderation.shouldPublishPublicly
          ? currentCommentCount + 1
          : currentCommentCount;

      transaction.set(commentRef, {
        'userId': currentUserId,
        'displayName': profile.displayName,
        'username': profile.username,
        'profileImageUrl': profile.profileImageUrl ?? '',
        'text': trimmedText,
        'visibilityStatus': moderation.visibilityStatus,
        'moderationStatus': moderation.moderationStatus,
        'moderationStage': moderation.shouldPublishPublicly
            ? 'client_text_scan'
            : 'awaiting_admin_review',
        'moderationReasons': moderation.moderationReasons,
        'moderationSummary': moderation.aiSummary,
        'aiDecision': moderation.aiDecision,
        'createdAt': FieldValue.serverTimestamp(),
      });

      transaction.set(reelRef, {
        'ownerUid': ownerUid,
        'fileName': fileName,
        'videoName': videoName,
        'commentCount': nextCommentCount,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });

    if (moderation.shouldQueueForReview) {
      await AdminContentService.createReviewAlert(
        contentType: 'comment',
        title: 'Comment review for $videoName',
        message: trimmedText,
        sourcePath: commentRef.path,
        ownerUid: currentUserId,
        aiDecision: moderation.aiDecision,
        aiSummary: moderation.aiSummary,
        categories: moderation.moderationReasons,
        severity: 'medium',
        metadata: <String, dynamic>{
          'fileName': fileName,
          'videoName': videoName,
          'reelOwnerUid': ownerUid,
          'commentId': commentRef.id,
        },
      );
      await ReelsUserNotificationService.addModerationNotification(
        userId: currentUserId,
        contentType: 'comment',
        action: 'flagged',
        fileName: fileName,
        videoName: videoName,
        commentText: trimmedText,
        message:
            'Your comment may violate the community guidelines and is pending admin review.',
      );
    } else if (ownerUid != currentUserId) {
      await _addNotification(
        ownerUid: ownerUid,
        type: ReelsNotificationType.comment,
        actorProfile: profile,
        fileName: fileName,
        videoName: videoName,
        commentText: trimmedText,
        commentId: commentRef.id,
      );
    }

    return ReelsCommentAddResult(
      comment: ReelsComment(
        id: commentRef.id,
        userId: currentUserId,
        displayName: profile.displayName,
        username: profile.username,
        text: trimmedText,
        profileImageUrl: profile.profileImageUrl,
        createdAt: DateTime.now(),
      ),
      commentCount: nextCommentCount,
      isPendingReview: !moderation.shouldPublishPublicly,
      feedbackMessage: moderation.shouldPublishPublicly
          ? 'Comment posted.'
          : moderation.feedbackMessage,
    );
  }

  static Future<ReelsCommentUpdateResult> updateComment({
    required String ownerUid,
    required String fileName,
    required String videoName,
    required String commentId,
    required String currentUserId,
    required String text,
    String? fallbackDisplayName,
    String? fallbackUsername,
    String? fallbackProfileImageUrl,
  }) async {
    final moderation = await ReelsModerationService.evaluateCommentSubmission(
      text: text,
      videoName: videoName,
    );

    final trimmedText = moderation.sanitizedText;
    if (trimmedText.isEmpty) {
      throw ReelsCommentModerationException(
        moderation.feedbackMessage.isNotEmpty
            ? moderation.feedbackMessage
            : 'Comment cannot be empty.',
      );
    }

    final profile = await loadUserProfile(
      uid: currentUserId,
      fallbackDisplayName: fallbackDisplayName,
      fallbackUsername: fallbackUsername,
      fallbackProfileImageUrl: fallbackProfileImageUrl,
    );

    final reelRef = _reelRef(ownerUid, fileName);
    final commentRef = reelRef.collection('comments').doc(commentId);
    late final int nextCommentCount;
    late final bool wasVisible;
    late final DateTime? createdAt;
    late final String previousText;

    await _firestore.runTransaction((transaction) async {
      final commentSnap = await transaction.get(commentRef);
      if (!commentSnap.exists) {
        throw StateError('Comment not found.');
      }

      final commentData = commentSnap.data() ?? <String, dynamic>{};
      final authorId = (commentData['userId'] as String?)?.trim() ?? '';
      if (authorId != currentUserId) {
        throw StateError('You can only edit your own comments.');
      }

      final createdTimestamp = commentData['createdAt'];
      createdAt = createdTimestamp is Timestamp
          ? createdTimestamp.toDate()
          : null;
      previousText = (commentData['text'] as String?)?.trim() ?? '';
      wasVisible = ReelsModerationService.isCommentVisible(commentData);

      final reelSnap = await transaction.get(reelRef);
      final currentCommentCount =
          (reelSnap.data()?['commentCount'] as num?)?.toInt() ?? 0;
      final willBeVisible = moderation.shouldPublishPublicly;
      var updatedCommentCount = currentCommentCount;
      if (wasVisible && !willBeVisible) {
        updatedCommentCount = currentCommentCount > 0
            ? currentCommentCount - 1
            : 0;
      } else if (!wasVisible && willBeVisible) {
        updatedCommentCount = currentCommentCount + 1;
      }
      nextCommentCount = updatedCommentCount;

      final editTimestamp = FieldValue.serverTimestamp();
      transaction.update(commentRef, {
        'displayName': profile.displayName,
        'username': profile.username,
        'profileImageUrl': profile.profileImageUrl ?? '',
        'text': trimmedText,
        'visibilityStatus': moderation.visibilityStatus,
        'moderationStatus': moderation.moderationStatus,
        'moderationStage': moderation.shouldPublishPublicly
            ? 'comment_edited'
            : 'awaiting_admin_review',
        'moderationReasons': moderation.moderationReasons,
        'moderationSummary': moderation.aiSummary,
        'aiDecision': moderation.aiDecision,
        'updatedAt': editTimestamp,
        'editedAt': editTimestamp,
        'isEdited': true,
      });

      transaction.set(reelRef, {
        'ownerUid': ownerUid,
        'fileName': fileName,
        'videoName': videoName,
        'commentCount': nextCommentCount,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });

    if (moderation.shouldQueueForReview) {
      await _deleteCommentNotificationsForComment(
        ownerUid: ownerUid,
        fileName: fileName,
        commentId: commentId,
        actorUserId: currentUserId,
        previousText: previousText,
      );
      await AdminContentService.createReviewAlert(
        contentType: 'comment',
        title: 'Comment review for $videoName',
        message: trimmedText,
        sourcePath: commentRef.path,
        ownerUid: currentUserId,
        aiDecision: moderation.aiDecision,
        aiSummary: moderation.aiSummary,
        categories: moderation.moderationReasons,
        severity: 'medium',
        metadata: <String, dynamic>{
          'fileName': fileName,
          'videoName': videoName,
          'reelOwnerUid': ownerUid,
          'commentId': commentRef.id,
          'edited': true,
        },
      );
      await ReelsUserNotificationService.addModerationNotification(
        userId: currentUserId,
        contentType: 'comment',
        action: 'flagged',
        fileName: fileName,
        videoName: videoName,
        commentText: trimmedText,
        message:
            'Your edited comment may violate the community guidelines and is pending admin review.',
      );
    } else if (ownerUid != currentUserId) {
      await _updateCommentNotificationsForComment(
        ownerUid: ownerUid,
        fileName: fileName,
        commentId: commentId,
        actorUserId: currentUserId,
        newCommentText: trimmedText,
        previousText: previousText,
      );
    }

    return ReelsCommentUpdateResult(
      comment: moderation.shouldPublishPublicly
          ? ReelsComment(
              id: commentId,
              userId: currentUserId,
              displayName: profile.displayName,
              username: profile.username,
              text: trimmedText,
              profileImageUrl: profile.profileImageUrl,
              createdAt: createdAt,
              updatedAt: DateTime.now(),
              isEdited: true,
            )
          : null,
      commentCount: nextCommentCount,
      isPendingReview: !moderation.shouldPublishPublicly,
      feedbackMessage: moderation.shouldPublishPublicly
          ? 'Comment updated.'
          : moderation.feedbackMessage,
    );
  }

  static Future<int> deleteComment({
    required String ownerUid,
    required String fileName,
    required String videoName,
    required String commentId,
    required String currentUserId,
  }) async {
    final reelRef = _reelRef(ownerUid, fileName);
    final commentRef = reelRef.collection('comments').doc(commentId);
    late final int nextCommentCount;
    late final String actorUserId;
    late final String previousText;
    late final bool wasVisible;

    await _firestore.runTransaction((transaction) async {
      final commentSnap = await transaction.get(commentRef);
      if (!commentSnap.exists) {
        throw StateError('Comment not found.');
      }

      final commentData = commentSnap.data() ?? <String, dynamic>{};
      actorUserId = (commentData['userId'] as String?)?.trim() ?? '';
      if (actorUserId.isEmpty ||
          (actorUserId != currentUserId && ownerUid != currentUserId)) {
        throw StateError('You do not have permission to delete this comment.');
      }

      previousText = (commentData['text'] as String?)?.trim() ?? '';
      wasVisible = ReelsModerationService.isCommentVisible(commentData);

      final reelSnap = await transaction.get(reelRef);
      final currentCommentCount =
          (reelSnap.data()?['commentCount'] as num?)?.toInt() ?? 0;
      nextCommentCount = wasVisible && currentCommentCount > 0
          ? currentCommentCount - 1
          : currentCommentCount;

      transaction.delete(commentRef);
      transaction.set(reelRef, {
        'ownerUid': ownerUid,
        'fileName': fileName,
        'videoName': videoName,
        'commentCount': nextCommentCount,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });

    await _deleteCommentNotificationsForComment(
      ownerUid: ownerUid,
      fileName: fileName,
      commentId: commentId,
      actorUserId: actorUserId,
      previousText: previousText,
    );

    return nextCommentCount;
  }

  static Future<void> deleteReel({
    required String ownerUid,
    required String fileName,
  }) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null || currentUserId != ownerUid) {
      throw StateError('You can only delete your own reels.');
    }

    final reelRef = _reelRef(ownerUid, fileName);
    final storageRef = _storage
        .ref()
        .child('Recorded')
        .child(ownerUid)
        .child(fileName);

    try {
      await storageRef.delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') {
        rethrow;
      }
    }

    try {
      await _deleteNotificationsForReel(ownerUid: ownerUid, fileName: fileName);
      await _deleteDocsInCollection(reelRef.collection('likes'));
      await _deleteDocsInCollection(reelRef.collection('comments'));
      await reelRef.delete();
    } catch (e) {
      debugPrint('Deleting reel metadata failed for $ownerUid/$fileName: $e');
    }
  }
}

Future<void> showReelCommentsSheet(
  BuildContext context, {
  required String ownerUid,
  required String fileName,
  required String videoName,
  ValueChanged<int>? onCommentCountChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return _ReelsCommentsSheet(
        ownerUid: ownerUid,
        fileName: fileName,
        videoName: videoName,
        onCommentCountChanged: onCommentCountChanged,
      );
    },
  );
}

class _ReelsCommentsSheet extends StatefulWidget {
  const _ReelsCommentsSheet({
    required this.ownerUid,
    required this.fileName,
    required this.videoName,
    this.onCommentCountChanged,
  });

  final String ownerUid;
  final String fileName;
  final String videoName;
  final ValueChanged<int>? onCommentCountChanged;

  @override
  State<_ReelsCommentsSheet> createState() => _ReelsCommentsSheetState();
}

class _ReelsCommentsSheetState extends State<_ReelsCommentsSheet> {
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();
  List<ReelsComment> _comments = [];
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    final comments = await ReelsSocialService.loadComments(
      ownerUid: widget.ownerUid,
      fileName: widget.fileName,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _comments = comments;
      _isLoading = false;
    });
    widget.onCommentCountChanged?.call(_comments.length);
  }

  String _getInitials(String value) {
    final cleaned = value.trim();
    if (cleaned.isEmpty) {
      return 'KA';
    }
    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return cleaned.substring(0, cleaned.length.clamp(0, 2)).toUpperCase();
  }

  String _formatTimestamp(DateTime? value) {
    if (value == null) {
      return 'Now';
    }

    final difference = DateTime.now().difference(value);
    if (difference.inMinutes < 1) {
      return 'Now';
    }
    if (difference.inHours < 1) {
      return '${difference.inMinutes}m';
    }
    if (difference.inDays < 1) {
      return '${difference.inHours}h';
    }
    if (difference.inDays < 7) {
      return '${difference.inDays}d';
    }
    return '${value.month}/${value.day}/${value.year}';
  }

  void _showSnackBar(String message, {Color color = const Color(0xFF123D4A)}) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Future<T?> _showRootDialog<T>(WidgetBuilder builder) {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    return showDialog<T>(
      context: rootNavigator.context,
      useRootNavigator: true,
      builder: builder,
    );
  }

  bool _canEditComment(ReelsComment comment) {
    return FirebaseAuth.instance.currentUser?.uid == comment.userId;
  }

  bool _canDeleteComment(ReelsComment comment) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      return false;
    }
    return currentUserId == comment.userId || currentUserId == widget.ownerUid;
  }

  bool _canReportComment(ReelsComment comment) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    return currentUserId != null && currentUserId != comment.userId;
  }

  Future<String?> _showReportReasonDialog() {
    final controller = TextEditingController();
    return _showRootDialog<String>((dialogContext) {
      return AlertDialog(
        title: const Text('Report comment'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          maxLength: 240,
          decoration: const InputDecoration(
            hintText: 'Tell the admin why this comment should be reviewed.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final reason = controller.text.trim();
              if (reason.isEmpty) {
                return;
              }
              Navigator.of(dialogContext).pop(reason);
            },
            child: const Text('Send report'),
          ),
        ],
      );
    }).whenComplete(controller.dispose);
  }

  Future<void> _reportComment(ReelsComment comment) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      _showSnackBar(
        'You must be logged in to report comments.',
        color: Colors.red,
      );
      return;
    }
    if (!_canReportComment(comment)) {
      return;
    }

    final reason = await _showReportReasonDialog();
    if (!mounted || reason == null || reason.trim().isEmpty) {
      return;
    }

    final emailPrefix =
        currentUser.email != null && currentUser.email!.isNotEmpty
        ? currentUser.email!.split('@').first.trim()
        : null;

    try {
      final reporterProfile = await ReelsSocialService.loadUserProfile(
        uid: currentUser.uid,
        fallbackDisplayName: currentUser.displayName,
        fallbackUsername: emailPrefix,
        fallbackProfileImageUrl: currentUser.photoURL,
      );
      await AdminContentService.submitUserReport(
        reporterUid: currentUser.uid,
        contentType: 'comment',
        targetPath: ReelsSocialService._reelRef(
          widget.ownerUid,
          widget.fileName,
        ).collection('comments').doc(comment.id).path,
        reason: reason,
        contentOwnerUid: comment.userId,
        title: 'User report for comment on ${widget.videoName}',
        previewText: comment.text,
        reporterDisplayName: reporterProfile.displayName,
        reporterUsername: reporterProfile.username,
        reporterEmail: currentUser.email,
        metadata: <String, dynamic>{
          'fileName': widget.fileName,
          'videoName': widget.videoName,
          'reelOwnerUid': widget.ownerUid,
          'commentId': comment.id,
          'reportedContentType': 'comment',
        },
      );
      _showSnackBar('Report sent to the admin for review.');
    } catch (_) {
      _showSnackBar('Unable to send the report right now.', color: Colors.red);
    }
  }

  Future<void> _showEditCommentDialog(ReelsComment comment) async {
    if (_isSubmitting || !_canEditComment(comment)) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) {
      return;
    }

    final updatedText = await _showRootDialog<String>(
      (_) => _EditCommentDialog(initialText: comment.text),
    );

    if (!mounted || updatedText == null) {
      return;
    }

    final trimmedText = updatedText.trim();
    if (trimmedText.isEmpty || trimmedText == comment.text.trim()) {
      return;
    }

    await _editComment(comment, trimmedText);
  }

  Future<void> _editComment(ReelsComment comment, String newText) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar(
        'You must be logged in to edit comments.',
        color: Colors.red,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final fallbackUsername =
          ReelsSocialService._emailUsername(user.email) ?? 'user';
      final result = await ReelsSocialService.updateComment(
        ownerUid: widget.ownerUid,
        fileName: widget.fileName,
        videoName: widget.videoName,
        commentId: comment.id,
        currentUserId: user.uid,
        text: newText,
        fallbackDisplayName: user.displayName,
        fallbackUsername: fallbackUsername,
        fallbackProfileImageUrl: user.photoURL,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        final index = _comments.indexWhere((item) => item.id == comment.id);
        if (index >= 0) {
          if (result.comment != null) {
            _comments[index] = result.comment!;
          } else {
            _comments.removeAt(index);
          }
        }
        _isSubmitting = false;
      });
      widget.onCommentCountChanged?.call(result.commentCount);
      if (result.feedbackMessage.isNotEmpty) {
        _showSnackBar(
          result.feedbackMessage,
          color: result.isPendingReview ? KawAIColors.deepTeal : Colors.green,
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isSubmitting = false);
      final feedback = e is ReelsCommentModerationException
          ? e.message
          : e is StateError
          ? e.message.toString()
          : 'Unable to update your comment right now.';
      _showSnackBar(feedback, color: Colors.red);
    }
  }

  Future<void> _deleteComment(ReelsComment comment) async {
    if (_isSubmitting || !_canDeleteComment(comment)) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) {
      return;
    }

    final confirmed = await _showRootDialog<bool>(
      (dialogContext) => AlertDialog(
        backgroundColor: KawAIColors.cream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Delete Comment',
          style: TextStyle(
            color: KawAIColors.deepTeal,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: const Text(
          'Delete this comment? This cannot be undone.',
          style: TextStyle(color: KawAIColors.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar(
        'You must be logged in to delete comments.',
        color: Colors.red,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final nextCommentCount = await ReelsSocialService.deleteComment(
        ownerUid: widget.ownerUid,
        fileName: widget.fileName,
        videoName: widget.videoName,
        commentId: comment.id,
        currentUserId: user.uid,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _comments.removeWhere((item) => item.id == comment.id);
        _isSubmitting = false;
      });
      widget.onCommentCountChanged?.call(nextCommentCount);
      _showSnackBar('Comment deleted.', color: Colors.red.shade700);
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isSubmitting = false);
      final feedback = e is StateError
          ? e.message.toString()
          : 'Unable to delete this comment right now.';
      _showSnackBar(feedback, color: Colors.red);
    }
  }

  Future<void> _submitComment() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar('You must be logged in to comment.', color: Colors.red);
      return;
    }

    final trimmed = _commentController.text.trim();
    if (trimmed.isEmpty || _isSubmitting) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final fallbackUsername =
          ReelsSocialService._emailUsername(user.email) ?? 'user';
      final result = await ReelsSocialService.addComment(
        ownerUid: widget.ownerUid,
        fileName: widget.fileName,
        videoName: widget.videoName,
        currentUserId: user.uid,
        text: trimmed,
        fallbackDisplayName: user.displayName,
        fallbackUsername: fallbackUsername,
        fallbackProfileImageUrl: user.photoURL,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        if (!result.isPendingReview) {
          _comments = [result.comment, ..._comments];
        }
        _commentController.clear();
        _isSubmitting = false;
      });
      widget.onCommentCountChanged?.call(result.commentCount);
      _commentFocusNode.unfocus();
      if (result.feedbackMessage.isNotEmpty) {
        _showSnackBar(
          result.feedbackMessage,
          color: result.isPendingReview ? KawAIColors.deepTeal : Colors.green,
        );
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isSubmitting = false);
      final feedback = e is ReelsCommentModerationException
          ? e.message
          : e is StateError
          ? e.message.toString()
          : 'Unable to post your comment right now.';
      _showSnackBar(feedback, color: Colors.red);
    }
  }

  Widget _buildCommentAvatar(ReelsComment comment) {
    final imageUrl = comment.profileImageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildCommentInitials(comment),
        ),
      );
    }
    return _buildCommentInitials(comment);
  }

  Widget _buildCommentInitials(ReelsComment comment) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: Color(0xFF123D4A),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          _getInitials(comment.displayName),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFFF8FBF8),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Comments',
                            style: TextStyle(
                              color: Color(0xFF0A4F20),
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.videoName,
                            style: const TextStyle(
                              color: Color(0xFF6B7B72),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${_comments.length}',
                      style: const TextStyle(
                        color: Color(0xFF123D4A),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF123D4A),
                        ),
                      )
                    : _comments.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: Color(0xFF123D4A),
                                size: 42,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'No comments yet.',
                                style: TextStyle(
                                  color: Color(0xFF0A4F20),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Start the conversation for this reel.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF6B7B72),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                        itemCount: _comments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final comment = _comments[index];
                          final canEditComment = _canEditComment(comment);
                          final canDeleteComment = _canDeleteComment(comment);
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildCommentAvatar(comment),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.04),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              comment.displayName,
                                              style: const TextStyle(
                                                color: Color(0xFF0A4F20),
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${_formatTimestamp(comment.createdAt)}${comment.isEdited ? ' (edited)' : ''}',
                                            style: const TextStyle(
                                              color: Color(0xFF8A9B91),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          if (canEditComment ||
                                              canDeleteComment ||
                                              _canReportComment(comment))
                                            PopupMenuButton<_CommentAction>(
                                              enabled: !_isSubmitting,
                                              padding: EdgeInsets.zero,
                                              splashRadius: 18,
                                              icon: const Icon(
                                                Icons.more_horiz_rounded,
                                                color: Color(0xFF8A9B91),
                                                size: 18,
                                              ),
                                              onSelected: (action) {
                                                unawaited(
                                                  _handleCommentActionSelection(
                                                    action,
                                                    comment,
                                                  ),
                                                );
                                              },
                                              itemBuilder: (menuContext) {
                                                final items =
                                                    <
                                                      PopupMenuEntry<
                                                        _CommentAction
                                                      >
                                                    >[];
                                                if (canEditComment) {
                                                  items.add(
                                                    const PopupMenuItem<
                                                      _CommentAction
                                                    >(
                                                      value:
                                                          _CommentAction.edit,
                                                      child: Text(
                                                        'Edit comment',
                                                      ),
                                                    ),
                                                  );
                                                }
                                                if (canDeleteComment) {
                                                  items.add(
                                                    const PopupMenuItem<
                                                      _CommentAction
                                                    >(
                                                      value:
                                                          _CommentAction.delete,
                                                      child: Text(
                                                        'Delete comment',
                                                      ),
                                                    ),
                                                  );
                                                }
                                                if (_canReportComment(
                                                  comment,
                                                )) {
                                                  items.add(
                                                    const PopupMenuItem<
                                                      _CommentAction
                                                    >(
                                                      value:
                                                          _CommentAction.report,
                                                      child: Text(
                                                        'Report comment',
                                                      ),
                                                    ),
                                                  );
                                                }
                                                return items;
                                              },
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '@${comment.username}',
                                        style: const TextStyle(
                                          color: Color(0xFF6B7B72),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        comment.text,
                                        style: const TextStyle(
                                          color: Color(0xFF22342A),
                                          fontSize: 14,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _commentController,
                        focusNode: _commentFocusNode,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: ReelsModerationService.maxCommentLength,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Write a comment...',
                          filled: true,
                          fillColor: const Color(0xFFF3F7F4),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _submitComment,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF123D4A),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Post',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on _ReelsCommentsSheetState {
  Future<void> _handleCommentActionSelection(
    _CommentAction action,
    ReelsComment comment,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 140));
    if (!mounted) {
      return;
    }

    if (action == _CommentAction.edit) {
      await _showEditCommentDialog(comment);
      return;
    }

    if (action == _CommentAction.report) {
      await _reportComment(comment);
      return;
    }

    await _deleteComment(comment);
  }
}

class _EditCommentDialog extends StatefulWidget {
  const _EditCommentDialog({required this.initialText});

  final String initialText;

  @override
  State<_EditCommentDialog> createState() => _EditCommentDialogState();
}

class _EditCommentDialogState extends State<_EditCommentDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: KawAIColors.cream,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
        'Edit Comment',
        style: TextStyle(
          color: KawAIColors.deepTeal,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: SingleChildScrollView(
        child: TextField(
          controller: _controller,
          minLines: 3,
          maxLines: 6,
          maxLength: ReelsModerationService.maxCommentLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Update your comment...',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF123D4A),
            foregroundColor: Colors.white,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class ReelsProfilePage extends StatefulWidget {
  const ReelsProfilePage({
    super.key,
    required this.userId,
    this.initialDisplayName,
    this.initialUsername,
    this.initialProfileImageUrl,
    this.initialRoleLabel,
  });

  final String userId;
  final String? initialDisplayName;
  final String? initialUsername;
  final String? initialProfileImageUrl;
  final String? initialRoleLabel;

  @override
  State<ReelsProfilePage> createState() => _ReelsProfilePageState();
}

class _ReelsProfilePageState extends State<ReelsProfilePage> {
  ReelsUserProfileData? _profile;
  List<ReelsProfileVideo> _videos = [];
  bool _isLoading = true;
  bool _isFollowBusy = false;
  int _followersCount = 0;
  int _followingCount = 0;
  int _likesCount = 0;
  bool _isFollowing = false;

  bool get _isOwnProfile =>
      FirebaseAuth.instance.currentUser?.uid == widget.userId;

  ReelsUserProfileData get _displayProfile {
    final profile = _profile;
    if (profile != null) {
      return profile;
    }

    final fallbackUsername = widget.initialUsername?.trim().isNotEmpty == true
        ? widget.initialUsername!.trim()
        : widget.userId.substring(0, widget.userId.length.clamp(0, 8));
    final fallbackName = widget.initialDisplayName?.trim().isNotEmpty == true
        ? widget.initialDisplayName!.trim()
        : fallbackUsername;

    return ReelsUserProfileData(
      uid: widget.userId,
      displayName: fallbackName,
      username: fallbackUsername.startsWith('@')
          ? fallbackUsername.substring(1)
          : fallbackUsername,
      roleLabel: widget.initialRoleLabel?.trim().isNotEmpty == true
          ? widget.initialRoleLabel!.trim()
          : 'KamAI User',
      profileImageUrl: widget.initialProfileImageUrl,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadProfilePage();
  }

  Future<void> _loadProfilePage() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final profile = await ReelsSocialService.loadUserProfile(
        uid: widget.userId,
        fallbackDisplayName: widget.initialDisplayName,
        fallbackUsername: widget.initialUsername,
        fallbackProfileImageUrl: widget.initialProfileImageUrl,
        fallbackRoleLabel: widget.initialRoleLabel,
      );

      final results = await Future.wait([
        ReelsSocialService.loadFollowState(
          userId: widget.userId,
          currentUserId: currentUserId,
        ),
        ReelsSocialService.loadVideosForUser(
          profile: profile,
          currentUserId: currentUserId,
        ),
      ]);

      final followState = results[0] as ReelsFollowState;
      final videos = results[1] as List<ReelsProfileVideo>;

      if (!mounted) {
        return;
      }

      setState(() {
        _profile = profile;
        _videos = videos;
        _followersCount = followState.followersCount;
        _followingCount = followState.followingCount;
        _isFollowing = followState.isFollowing;
        _likesCount = _totalLikes(videos);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Profile page load failed for ${widget.userId}: $e');
      if (!mounted) {
        return;
      }
      setState(() => _isLoading = false);
    }
  }

  int _totalLikes(List<ReelsProfileVideo> videos) {
    // ignore: avoid_types_as_parameter_names
    return videos.fold(0, (sum, video) => sum + video.likeCount);
  }

  String _formatCount(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return '$value';
  }

  String _getInitials(String value) {
    final cleaned = value.trim();
    if (cleaned.isEmpty) {
      return 'KA';
    }
    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return cleaned.substring(0, cleaned.length.clamp(0, 2)).toUpperCase();
  }

  Future<void> _toggleFollow() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      _showSnackBar('You must be logged in to follow users.');
      return;
    }
    if (_isOwnProfile || _isFollowBusy) {
      return;
    }

    setState(() => _isFollowBusy = true);
    try {
      final followState = await ReelsSocialService.toggleFollow(
        userId: widget.userId,
        currentUserId: currentUserId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _followersCount = followState.followersCount;
        _followingCount = followState.followingCount;
        _isFollowing = followState.isFollowing;
      });
    } catch (e) {
      _showSnackBar('Unable to update follow status right now.');
    } finally {
      if (mounted) {
        setState(() => _isFollowBusy = false);
      }
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF123D4A),
      ),
    );
  }

  Future<void> _openViewer(int initialIndex) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ReelsUserViewerPage(
          profile: _displayProfile,
          videos: _videos,
          initialIndex: initialIndex,
        ),
      ),
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _likesCount = _totalLikes(_videos);
    });
  }

  Widget _buildProfileAvatar(ReelsUserProfileData profile) {
    final imageUrl = profile.profileImageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: 92,
          height: 92,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildInitialsAvatar(profile),
        ),
      );
    }
    return _buildInitialsAvatar(profile);
  }

  Widget _buildInitialsAvatar(ReelsUserProfileData profile) {
    return Container(
      width: 92,
      height: 92,
      decoration: const BoxDecoration(
        color: Color(0xFF123D4A),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          _getInitials(profile.displayName),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildStat(String label, int value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _formatCount(value),
          style: const TextStyle(
            color: Color(0xFF123D4A),
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6B7B72),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _displayProfile;

    return Scaffold(
      backgroundColor: const Color(0xFFF5FBF6),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFFEAF7EE),
                    Colors.white,
                    const Color(0xFFF4FAF6),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.13,
                child: Image.asset(
                  'assets/bg.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Positioned(
            top: 168,
            left: -56,
            child: _DecorativeCircle(
              color: const Color(0xFF123D4A).withOpacity(0.12),
              size: 118,
            ),
          ),
          Positioned(
            top: 252,
            right: -34,
            child: _DecorativeCircle(
              color: const Color(0xFF123D4A).withOpacity(0.18),
              size: 126,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Container(
                  height: 78,
                  decoration: const BoxDecoration(
                    color: Color(0xFF123D4A),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(34),
                      bottomRight: Radius.circular(34),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                      Expanded(
                        child: Text(
                          profile.username,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: const Color(0xFF123D4A),
                    onRefresh: _loadProfilePage,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        18,
                        16,
                        MediaQuery.of(context).padding.bottom + 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 92,
                                      height: 92,
                                      child: CircularProgressIndicator(
                                        color: Color(0xFF123D4A),
                                        strokeWidth: 3,
                                      ),
                                    )
                                  : _buildProfileAvatar(profile),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            profile.displayName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF0A4F20),
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            profile.handle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF123D4A),
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF123D4A),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                profile.roleLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 18,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.82),
                              borderRadius: BorderRadius.circular(26),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 18,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _buildStat('Likes', _likesCount),
                                _buildStat('Followers', _followersCount),
                                _buildStat('Following', _followingCount),
                              ],
                            ),
                          ),
                          if (!_isOwnProfile) ...[
                            const SizedBox(height: 18),
                            Center(
                              child: SizedBox(
                                width: 190,
                                height: 46,
                                child: ElevatedButton(
                                  onPressed: _isFollowBusy
                                      ? null
                                      : _toggleFollow,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _isFollowing
                                        ? Colors.white
                                        : const Color(0xFF123D4A),
                                    foregroundColor: _isFollowing
                                        ? const Color(0xFF123D4A)
                                        : Colors.white,
                                    elevation: 0,
                                    side: BorderSide(
                                      color: const Color(
                                        0xFF123D4A,
                                      ).withOpacity(_isFollowing ? 0.55 : 0),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  child: _isFollowBusy
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Color(0xFF123D4A),
                                          ),
                                        )
                                      : Text(
                                          _isFollowing ? 'Following' : 'Follow',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.86),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.grid_view_rounded,
                                  color: Color(0xFF123D4A),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Videos',
                                  style: TextStyle(
                                    color: Color(0xFF123D4A),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (_isLoading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: Color(0xFF123D4A),
                                ),
                              ),
                            )
                          else if (_videos.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.84),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: const Column(
                                children: [
                                  Icon(
                                    Icons.video_collection_outlined,
                                    color: Color(0xFF123D4A),
                                    size: 44,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'No reels uploaded yet.',
                                    style: TextStyle(
                                      color: Color(0xFF0A4F20),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Videos shared by this user will appear here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Color(0xFF6B7B72),
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _videos.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                    childAspectRatio: 0.58,
                                  ),
                              itemBuilder: (context, index) {
                                final video = _videos[index];
                                return _ReelsProfileVideoTile(
                                  video: video,
                                  formatCount: _formatCount,
                                  onTap: () => _openViewer(index),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReelsProfileVideoTile extends StatelessWidget {
  const _ReelsProfileVideoTile({
    required this.video,
    required this.formatCount,
    required this.onTap,
  });

  final ReelsProfileVideo video;
  final String Function(int) formatCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            FutureBuilder<Uint8List?>(
              future: _ReelsThumbnailCache.instance.loadThumbnail(video),
              builder: (context, snapshot) {
                final bytes = snapshot.data;
                if (bytes != null && bytes.isNotEmpty) {
                  return Image.memory(bytes, fit: BoxFit.cover);
                }

                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xFF123D4A),
                        const Color(0xFF005B21),
                        Colors.black.withOpacity(0.95),
                      ],
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.play_circle_fill_rounded,
                      color: Colors.white70,
                      size: 34,
                    ),
                  ),
                );
              },
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Color(0x22000000),
                    Color(0x99000000),
                  ],
                ),
              ),
            ),
            Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.28),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Row(
                children: [
                  const Icon(Icons.favorite, color: Colors.white, size: 14),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      formatCount(video.likeCount),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReelsThumbnailCache {
  _ReelsThumbnailCache._();

  static final _ReelsThumbnailCache instance = _ReelsThumbnailCache._();

  final Map<String, Uint8List?> _memoryCache = {};
  final Map<String, Future<Uint8List?>> _pendingLoads = {};

  Future<Uint8List?> loadThumbnail(ReelsProfileVideo video) {
    final key = '${video.uid}_${video.fileName}'.replaceAll(
      RegExp(r'[^A-Za-z0-9_.-]'),
      '_',
    );

    if (_memoryCache.containsKey(key)) {
      return Future.value(_memoryCache[key]);
    }

    final pending = _pendingLoads[key];
    if (pending != null) {
      return pending;
    }

    final future = _loadOrGenerate(key, video).whenComplete(() {
      _pendingLoads.remove(key);
    });
    _pendingLoads[key] = future;
    return future;
  }

  Future<Directory> _thumbnailDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final directory = Directory('${docs.path}/reels_thumbnails');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<Uint8List?> _loadOrGenerate(
    String key,
    ReelsProfileVideo video,
  ) async {
    try {
      final directory = await _thumbnailDirectory();
      final file = File('${directory.path}/$key.jpg');
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        _memoryCache[key] = bytes;
        return bytes;
      }

      final player = Player();
      try {
        await player.setVolume(0);
        await player.open(Media(video.downloadUrl), play: true);
        await Future.delayed(const Duration(milliseconds: 900));
        await player.pause();
        await Future.delayed(const Duration(milliseconds: 200));
        final bytes = await player.screenshot(format: 'image/jpeg');
        if (bytes != null && bytes.isNotEmpty) {
          await file.writeAsBytes(bytes, flush: true);
          _memoryCache[key] = bytes;
          return bytes;
        }
      } finally {
        await player.dispose();
      }
    } catch (e) {
      debugPrint('Thumbnail generation failed for ${video.fileName}: $e');
    }

    _memoryCache[key] = null;
    return null;
  }
}

class _ReelsUserViewerPage extends StatefulWidget {
  const _ReelsUserViewerPage({
    required this.profile,
    required this.videos,
    required this.initialIndex,
  });

  final ReelsUserProfileData profile;
  final List<ReelsProfileVideo> videos;
  final int initialIndex;

  @override
  State<_ReelsUserViewerPage> createState() => _ReelsUserViewerPageState();
}

class _ReelsUserViewerPageState extends State<_ReelsUserViewerPage> {
  static const int _keepAliveRadius = 1;

  late final PageController _pageController;
  late int _currentIndex;
  int _playRequestToken = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPlayersAround(_currentIndex);
      unawaited(_activateVideo(_currentIndex));
      _primeAround(_currentIndex);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    for (final video in widget.videos) {
      video.disposePlayer();
    }
    super.dispose();
  }

  String _getInitials(String value) {
    final cleaned = value.trim();
    if (cleaned.isEmpty) {
      return 'KA';
    }
    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return cleaned.substring(0, cleaned.length.clamp(0, 2)).toUpperCase();
  }

  String _formatCount(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return '$value';
  }

  Future<void> _prepareVideo(int index) async {
    if (index < 0 || index >= widget.videos.length) {
      return;
    }

    final video = widget.videos[index];
    video.ensurePlayer();
    final generation = video.playerGeneration;
    final startedPreparing = !video.isInitialized && !video.isPreparing;

    if (startedPreparing && mounted && _currentIndex == index) {
      setState(() {});
    }

    try {
      await video.prepare(() async {
        await video.player.open(Media(video.downloadUrl), play: false);
      });

      if (video.playerGeneration != generation || !video.hasPlayer) {
        return;
      }

      video.isInitialized = true;
      if (mounted && _currentIndex == index) {
        setState(() {});
      }
    } catch (e) {
      if (video.playerGeneration == generation) {
        video.isInitialized = false;
      }
      debugPrint('Viewer prepare failed for ${video.fileName}: $e');
    }
  }

  Future<void> _activateVideo(int index) async {
    if (index < 0 || index >= widget.videos.length) {
      return;
    }

    final requestToken = ++_playRequestToken;

    for (int i = 0; i < widget.videos.length; i++) {
      if (i != index &&
          widget.videos[i].hasPlayer &&
          widget.videos[i].isInitialized) {
        unawaited(widget.videos[i].player.pause());
      }
    }

    await _prepareVideo(index);

    if (!mounted ||
        requestToken != _playRequestToken ||
        _currentIndex != index ||
        !widget.videos[index].hasPlayer) {
      if (widget.videos[index].hasPlayer) {
        unawaited(widget.videos[index].player.pause());
      }
      return;
    }

    try {
      await widget.videos[index].player.play();
    } catch (e) {
      debugPrint(
        'Viewer activate failed for ${widget.videos[index].fileName}: $e',
      );
    }
  }

  void _syncPlayersAround(int centerIndex) {
    for (int i = 0; i < widget.videos.length; i++) {
      if ((i - centerIndex).abs() <= _keepAliveRadius) {
        widget.videos[i].ensurePlayer();
      } else if (widget.videos[i].hasPlayer) {
        widget.videos[i].disposePlayer();
      }
    }
  }

  void _primeAround(int centerIndex) {
    unawaited(_prepareVideo(centerIndex + 1));
    unawaited(_prepareVideo(centerIndex - 1));
  }

  void _onPageChanged(int index) {
    if (_currentIndex < widget.videos.length &&
        widget.videos[_currentIndex].hasPlayer) {
      unawaited(widget.videos[_currentIndex].player.pause());
    }

    for (int i = 0; i < widget.videos.length; i++) {
      if ((i - index).abs() > _keepAliveRadius && widget.videos[i].hasPlayer) {
        widget.videos[i].disposePlayer();
      }
    }

    _syncPlayersAround(index);
    setState(() => _currentIndex = index);
    unawaited(_activateVideo(index));
    _primeAround(index);
  }

  Future<void> _toggleLike(int index) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      _showSnackBar('You must be logged in to like reels.');
      return;
    }

    final video = widget.videos[index];
    if (video.isLikeBusy) {
      return;
    }

    setState(() => video.isLikeBusy = true);
    try {
      final socialState = await ReelsSocialService.toggleLike(
        ownerUid: video.uid,
        fileName: video.fileName,
        currentUserId: currentUserId,
        videoName: video.videoName,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        video.isLiked = socialState.isLiked;
        video.likeCount = socialState.likeCount;
      });
    } catch (e) {
      _showSnackBar('Unable to update likes right now.');
    } finally {
      if (mounted) {
        setState(() => video.isLikeBusy = false);
      }
    }
  }

  Future<void> _openComments(int index) async {
    if (index < 0 || index >= widget.videos.length) {
      return;
    }

    final video = widget.videos[index];
    await showReelCommentsSheet(
      context,
      ownerUid: video.uid,
      fileName: video.fileName,
      videoName: video.videoName,
      onCommentCountChanged: (commentCount) {
        if (!mounted) {
          return;
        }
        setState(() => video.commentCount = commentCount);
      },
    );
  }

  bool _canReportVideo(ReelsProfileVideo video) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    return currentUserId != null && currentUserId != video.uid;
  }

  Future<String?> _showReportReasonDialog() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Report reel'),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 3,
            maxLines: 5,
            maxLength: 240,
            decoration: const InputDecoration(
              hintText: 'Tell the moderator why this reel should be reviewed.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final reason = controller.text.trim();
                if (reason.isEmpty) {
                  return;
                }
                Navigator.of(dialogContext).pop(reason);
              },
              child: const Text('Send report'),
            ),
          ],
        );
      },
    ).whenComplete(controller.dispose);
  }

  Future<void> _reportVideo(int index) async {
    if (index < 0 || index >= widget.videos.length) {
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      _showSnackBar('You must be logged in to report reels.');
      return;
    }

    final video = widget.videos[index];
    if (!_canReportVideo(video)) {
      return;
    }

    final reason = await _showReportReasonDialog();
    if (!mounted || reason == null || reason.trim().isEmpty) {
      return;
    }

    final emailPrefix =
        currentUser.email != null && currentUser.email!.isNotEmpty
        ? currentUser.email!.split('@').first.trim()
        : null;

    try {
      final reporterProfile = await ReelsSocialService.loadUserProfile(
        uid: currentUser.uid,
        fallbackDisplayName: currentUser.displayName,
        fallbackUsername: emailPrefix,
        fallbackProfileImageUrl: currentUser.photoURL,
      );
      await AdminContentService.submitUserReport(
        reporterUid: currentUser.uid,
        contentType: 'video',
        targetPath: ReelsModerationService.reelRef(
          video.uid,
          video.fileName,
        ).path,
        reason: reason,
        contentOwnerUid: video.uid,
        title: 'User report for ${video.videoName}',
        previewText: 'Reel: ${video.videoName}',
        reporterDisplayName: reporterProfile.displayName,
        reporterUsername: reporterProfile.username,
        reporterEmail: currentUser.email,
        metadata: <String, dynamic>{
          'fileName': video.fileName,
          'videoName': video.videoName,
          'reelOwnerUid': video.uid,
          'reportedContentType': 'reel',
        },
      );
      _showSnackBar('Report sent to the moderator for review.');
    } catch (_) {
      _showSnackBar('Unable to send the report right now.');
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF123D4A),
      ),
    );
  }

  Widget _buildViewerAvatar() {
    final imageUrl = widget.profile.profileImageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildInitialAvatar(),
        ),
      );
    }
    return _buildInitialAvatar();
  }

  Widget _buildInitialAvatar() {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: Color(0xFF123D4A),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          _getInitials(widget.profile.displayName),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentVideo = widget.videos[_currentIndex];
    final canReportVideo = _canReportVideo(currentVideo);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: widget.videos.length,
            onPageChanged: _onPageChanged,
            itemBuilder: (context, index) {
              final video = widget.videos[index];
              return GestureDetector(
                onTap: () {
                  if (!video.hasPlayer) {
                    return;
                  }
                  video.player.state.playing
                      ? video.player.pause()
                      : video.player.play();
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(color: Colors.black),
                    if (video.hasPlayer)
                      Video(
                        controller: video.videoController,
                        controls: NoVideoControls,
                        fit: BoxFit.cover,
                      ),
                    if (index == _currentIndex && !video.isInitialized)
                      const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF123D4A),
                        ),
                      ),
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.transparent,
                              Color(0x55000000),
                              Color(0xC0000000),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      right: 84,
                      bottom: 96,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              _buildViewerAvatar(),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.profile.username,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.profile.displayName,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${_formatCount(video.likeCount)} likes',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            video.videoName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              height: 1.35,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 110,
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: () => _toggleLike(index),
                            child: Column(
                              children: [
                                Icon(
                                  video.isLiked
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: video.isLiked
                                      ? Colors.red
                                      : Colors.white,
                                  size: 32,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _formatCount(video.likeCount),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          GestureDetector(
                            onTap: () => _openComments(index),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _formatCount(video.commentCount),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                  Expanded(
                    child: Text(
                      widget.profile.username,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: canReportVideo
                        ? PopupMenuButton<_ProfileVideoAction>(
                            color: const Color(0xFF1F1F1F),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            icon: const Icon(
                              Icons.more_horiz_rounded,
                              color: Colors.white,
                            ),
                            onSelected: (action) {
                              if (action == _ProfileVideoAction.report) {
                                unawaited(_reportVideo(_currentIndex));
                              }
                            },
                            itemBuilder: (context) {
                              return const [
                                PopupMenuItem<_ProfileVideoAction>(
                                  value: _ProfileVideoAction.report,
                                  child: Text(
                                    'Report reel',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              ];
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DecorativeCircle extends StatelessWidget {
  const _DecorativeCircle({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
