import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:kamai/services/reels_user_notification_service.dart';

List<String> _adminStringListFrom(dynamic value) {
  if (value is Iterable) {
    return value
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }
  return const <String>[];
}

DateTime? _adminDateTimeFromValue(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  return null;
}

class AdminNotificationItem {
  const AdminNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.severity,
    required this.isRead,
    required this.createdAt,
    required this.metadata,
  });

  final String id;
  final String type;
  final String title;
  final String message;
  final String severity;
  final bool isRead;
  final DateTime? createdAt;
  final Map<String, dynamic> metadata;

  factory AdminNotificationItem.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    final createdAtValue = data['createdAt'];
    return AdminNotificationItem(
      id: snapshot.id,
      type: (data['type'] as String?)?.trim() ?? 'moderation',
      title: (data['title'] as String?)?.trim() ?? 'Admin alert',
      message: (data['message'] as String?)?.trim() ?? '',
      severity: (data['severity'] as String?)?.trim() ?? 'medium',
      isRead: data['isRead'] == true,
      createdAt: createdAtValue is Timestamp ? createdAtValue.toDate() : null,
      metadata: Map<String, dynamic>.from(
        (data['metadata'] as Map?) ?? const <String, dynamic>{},
      ),
    );
  }
}

class AdminAnnouncement {
  const AdminAnnouncement({
    required this.id,
    required this.title,
    required this.message,
    required this.imageUrl,
    required this.isActive,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final String? imageUrl;
  final bool isActive;
  final DateTime? createdAt;

  factory AdminAnnouncement.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    final createdAtValue = data['createdAt'];
    return AdminAnnouncement(
      id: snapshot.id,
      title: (data['title'] as String?)?.trim() ?? 'Announcement',
      message: (data['message'] as String?)?.trim() ?? '',
      imageUrl: (data['imageUrl'] as String?)?.trim().isNotEmpty == true
          ? (data['imageUrl'] as String).trim()
          : null,
      isActive: data['isActive'] == true,
      createdAt: createdAtValue is Timestamp ? createdAtValue.toDate() : null,
    );
  }
}

class AdminQueueItem {
  const AdminQueueItem({
    required this.id,
    required this.contentType,
    required this.status,
    required this.sourcePath,
    required this.ownerUid,
    required this.title,
    required this.previewText,
    required this.aiDecision,
    required this.aiSummary,
    required this.categories,
    required this.updatedAt,
    required this.metadata,
  });

  final String id;
  final String contentType;
  final String status;
  final String sourcePath;
  final String ownerUid;
  final String title;
  final String previewText;
  final String aiDecision;
  final String aiSummary;
  final List<String> categories;
  final DateTime? updatedAt;
  final Map<String, dynamic> metadata;

  bool get needsReview => status == 'needs_review';

  factory AdminQueueItem.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    final updatedAtValue = data['updatedAt'];
    return AdminQueueItem(
      id: snapshot.id,
      contentType: (data['contentType'] as String?)?.trim() ?? 'unknown',
      status: (data['status'] as String?)?.trim() ?? 'needs_review',
      sourcePath: (data['sourcePath'] as String?)?.trim() ?? '',
      ownerUid: (data['ownerUid'] as String?)?.trim() ?? '',
      title: (data['title'] as String?)?.trim() ?? 'Flagged content',
      previewText: (data['previewText'] as String?)?.trim() ?? '',
      aiDecision: (data['aiDecision'] as String?)?.trim() ?? 'needs_review',
      aiSummary: (data['aiSummary'] as String?)?.trim() ?? '',
      categories: ((data['categories'] as List?) ?? const [])
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false),
      updatedAt: updatedAtValue is Timestamp ? updatedAtValue.toDate() : null,
      metadata: Map<String, dynamic>.from(
        (data['metadata'] as Map?) ?? const <String, dynamic>{},
      ),
    );
  }
}

class AdminOverviewStats {
  const AdminOverviewStats({
    required this.pendingReviews,
    required this.unreadAlerts,
    required this.activeAnnouncements,
    required this.totalUsers,
    required this.totalVideos,
    required this.liveVideos,
    required this.hiddenVideos,
  });

  final int pendingReviews;
  final int unreadAlerts;
  final int activeAnnouncements;
  final int totalUsers;
  final int totalVideos;
  final int liveVideos;
  final int hiddenVideos;
}

class AdminVideoItem {
  const AdminVideoItem({
    required this.id,
    required this.sourcePath,
    required this.ownerUid,
    required this.ownerName,
    required this.ownerEmail,
    required this.fileName,
    required this.videoName,
    required this.visibilityStatus,
    required this.moderationStatus,
    required this.aiReviewPending,
    required this.likeCount,
    required this.commentCount,
    required this.moderationSummary,
    required this.categories,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String sourcePath;
  final String ownerUid;
  final String ownerName;
  final String ownerEmail;
  final String fileName;
  final String videoName;
  final String visibilityStatus;
  final String moderationStatus;
  final bool aiReviewPending;
  final int likeCount;
  final int commentCount;
  final String moderationSummary;
  final List<String> categories;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isLive =>
      visibilityStatus != 'hidden' &&
      !const <String>{
        'blocked',
        'rejected',
        'removed',
      }.contains(moderationStatus);
  bool get needsReview =>
      moderationStatus == 'needs_review' ||
      moderationStatus == 'pending_ai_review';

  factory AdminVideoItem.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> snapshot, {
    Map<String, dynamic> ownerData = const <String, dynamic>{},
  }) {
    final data = snapshot.data();
    final ownerName = (ownerData['name'] as String?)?.trim().isNotEmpty == true
        ? (ownerData['name'] as String).trim()
        : (ownerData['username'] as String?)?.trim().isNotEmpty == true
        ? (ownerData['username'] as String).trim()
        : 'Unknown uploader';

    return AdminVideoItem(
      id: snapshot.id,
      sourcePath: snapshot.reference.path,
      ownerUid: (data['ownerUid'] as String?)?.trim() ?? '',
      ownerName: ownerName,
      ownerEmail: (ownerData['email'] as String?)?.trim() ?? '',
      fileName: (data['fileName'] as String?)?.trim() ?? '',
      videoName: (data['videoName'] as String?)?.trim() ?? 'Untitled reel',
      visibilityStatus:
          (data['visibilityStatus'] as String?)?.trim().toLowerCase() ??
          'hidden',
      moderationStatus:
          (data['moderationStatus'] as String?)?.trim().toLowerCase() ??
          'pending_ai_review',
      aiReviewPending: data['aiReviewPending'] == true,
      likeCount: (data['likeCount'] as num?)?.toInt() ?? 0,
      commentCount: (data['commentCount'] as num?)?.toInt() ?? 0,
      moderationSummary: (data['moderationSummary'] as String?)?.trim() ?? '',
      categories: _adminStringListFrom(
        data['moderationReasons'] ?? data['categories'],
      ),
      createdAt: _adminDateTimeFromValue(
        data['submittedAt'] ?? data['createdAt'] ?? data['updatedAt'],
      ),
      updatedAt: _adminDateTimeFromValue(data['updatedAt']),
    );
  }
}

class AdminContentService {
  AdminContentService._();

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  static CollectionReference<Map<String, dynamic>> get _notificationRef =>
      _firestore.collection('admin_notifications');
  static CollectionReference<Map<String, dynamic>> get _announcementRef =>
      _firestore.collection('announcements');
  static CollectionReference<Map<String, dynamic>> get _queueRef =>
      _firestore.collection('moderation_queue');
  static CollectionReference<Map<String, dynamic>> get _reportRef =>
      _firestore.collection('content_reports');

  static CollectionReference<Map<String, dynamic>> _announcementReceiptRef(
    String userId,
  ) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('announcement_receipts');
  }

  static Future<String> _uploadAnnouncementImage({
    required Uint8List bytes,
    required String announcementId,
    required String adminUid,
    required String fileName,
    required String contentType,
  }) async {
    final sanitizedName = fileName.trim().isEmpty
        ? 'announcement_image.jpg'
        : fileName.trim().replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    final ref = _storage.ref().child(
      'announcements/$adminUid/$announcementId/$sanitizedName',
    );
    await ref.putData(bytes, SettableMetadata(contentType: contentType));
    return ref.getDownloadURL();
  }

  static Future<void> _deleteAnnouncementImage(String? imageUrl) async {
    final normalized = imageUrl?.trim();
    if (normalized == null || normalized.isEmpty) {
      return;
    }
    try {
      await _storage.refFromURL(normalized).delete();
    } catch (error) {
      debugPrint('Failed to delete announcement image: $error');
    }
  }

  static String queueItemId({
    required String contentType,
    required String sourcePath,
  }) {
    return '${contentType}_$sourcePath'.replaceAll(
      RegExp(r'[^A-Za-z0-9_.-]'),
      '_',
    );
  }

  static Stream<List<AdminNotificationItem>> adminNotificationsStream() {
    return _notificationRef
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map(AdminNotificationItem.fromDoc).toList(),
        );
  }

  static Stream<List<AdminQueueItem>> flaggedContentStream() {
    return _queueRef.snapshots().map((snapshot) {
      final items =
          snapshot.docs
              .map(AdminQueueItem.fromDoc)
              .where((item) => item.status == 'needs_review')
              .toList()
            ..sort(
              (a, b) => (b.updatedAt ?? DateTime(0)).compareTo(
                a.updatedAt ?? DateTime(0),
              ),
            );
      return items;
    });
  }

  static Stream<List<AdminAnnouncement>> announcementsStream() {
    return _announcementRef
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(AdminAnnouncement.fromDoc).toList(),
        );
  }

  static Future<AdminAnnouncement?> loadLatestActiveAnnouncement() async {
    final snapshot = await _announcementRef
        .where('isActive', isEqualTo: true)
        .get();
    final docs = snapshot.docs.toList()
      ..sort((a, b) {
        final aCreatedAt =
            (a.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(0);
        final bCreatedAt =
            (b.data()['createdAt'] as Timestamp?)?.toDate() ?? DateTime(0);
        return bCreatedAt.compareTo(aCreatedAt);
      });
    if (docs.isEmpty) {
      return null;
    }
    return AdminAnnouncement.fromDoc(docs.first);
  }

  static Future<AdminAnnouncement?> loadLatestActiveAnnouncementForUser({
    required String userId,
  }) async {
    final announcement = await loadLatestActiveAnnouncement();
    if (announcement == null || !announcement.isActive) {
      return null;
    }

    final receipt = await _announcementReceiptRef(
      userId,
    ).doc(announcement.id).get();
    if (receipt.exists) {
      return null;
    }

    return announcement;
  }

  static Future<void> markAnnouncementSeen({
    required String userId,
    required String announcementId,
  }) {
    return _announcementReceiptRef(userId).doc(announcementId).set({
      'announcementId': announcementId,
      'seenAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<AdminOverviewStats> loadOverviewStats() async {
    final results = await Future.wait<QuerySnapshot<Map<String, dynamic>>>([
      _queueRef.where('status', isEqualTo: 'needs_review').get(),
      _notificationRef.where('isRead', isEqualTo: false).get(),
      _announcementRef.where('isActive', isEqualTo: true).get(),
      _firestore.collection('users').get(),
      _firestore.collection('reels_meta').get(),
    ]);

    final videosSnapshot = results[4];
    final totalVideos = videosSnapshot.size;
    final liveVideos = videosSnapshot.docs.where((doc) {
      return _isVideoLive(doc.data());
    }).length;
    final hiddenVideos = totalVideos - liveVideos;

    return AdminOverviewStats(
      pendingReviews: results[0].size,
      unreadAlerts: results[1].size,
      activeAnnouncements: results[2].size,
      totalUsers: results[3].size,
      totalVideos: totalVideos,
      liveVideos: liveVideos,
      hiddenVideos: hiddenVideos,
    );
  }

  static Stream<AdminOverviewStats> overviewStatsStream() {
    final controller = StreamController<AdminOverviewStats>.broadcast();
    var pendingReviews = 0;
    var unreadAlerts = 0;
    var activeAnnouncements = 0;
    var totalUsers = 0;
    var totalVideos = 0;
    var liveVideos = 0;
    var hiddenVideos = 0;

    void emit() {
      if (controller.isClosed) {
        return;
      }
      controller.add(
        AdminOverviewStats(
          pendingReviews: pendingReviews,
          unreadAlerts: unreadAlerts,
          activeAnnouncements: activeAnnouncements,
          totalUsers: totalUsers,
          totalVideos: totalVideos,
          liveVideos: liveVideos,
          hiddenVideos: hiddenVideos,
        ),
      );
    }

    final subscriptions = <StreamSubscription<dynamic>>[
      _queueRef.where('status', isEqualTo: 'needs_review').snapshots().listen((
        snapshot,
      ) {
        pendingReviews = snapshot.size;
        emit();
      }, onError: controller.addError),
      _notificationRef.where('isRead', isEqualTo: false).snapshots().listen((
        snapshot,
      ) {
        unreadAlerts = snapshot.size;
        emit();
      }, onError: controller.addError),
      _announcementRef.where('isActive', isEqualTo: true).snapshots().listen((
        snapshot,
      ) {
        activeAnnouncements = snapshot.size;
        emit();
      }, onError: controller.addError),
      _firestore.collection('users').snapshots().listen((snapshot) {
        totalUsers = snapshot.size;
        emit();
      }, onError: controller.addError),
      _firestore.collection('reels_meta').snapshots().listen((snapshot) {
        totalVideos = snapshot.size;
        liveVideos = snapshot.docs
            .where((doc) => _isVideoLive(doc.data()))
            .length;
        hiddenVideos = totalVideos - liveVideos;
        emit();
      }, onError: controller.addError),
    ];

    controller.onCancel = () async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    };

    return controller.stream;
  }

  static Stream<List<AdminVideoItem>> adminVideosStream() {
    return _firestore
        .collection('reels_meta')
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
          final ownerIds = snapshot.docs
              .map((doc) => (doc.data()['ownerUid'] as String?)?.trim() ?? '')
              .where((uid) => uid.isNotEmpty)
              .toSet()
              .toList(growable: false);

          final ownerDocs = await Future.wait(
            ownerIds.map(
              (uid) => _firestore.collection('users').doc(uid).get(),
            ),
          );

          final ownerData = <String, Map<String, dynamic>>{};
          for (final ownerSnapshot in ownerDocs) {
            ownerData[ownerSnapshot.id] =
                ownerSnapshot.data() ?? const <String, dynamic>{};
          }

          final items =
              snapshot.docs
                  .map(
                    (doc) => AdminVideoItem.fromDoc(
                      doc,
                      ownerData:
                          ownerData[(doc.data()['ownerUid'] as String?)
                                  ?.trim() ??
                              ''] ??
                          const <String, dynamic>{},
                    ),
                  )
                  .toList(growable: false)
                ..sort(
                  (a, b) => (b.updatedAt ?? DateTime(0)).compareTo(
                    a.updatedAt ?? DateTime(0),
                  ),
                );
          return items;
        });
  }

  static Future<String?> loadVideoDownloadUrl(AdminVideoItem item) async {
    if (item.ownerUid.isEmpty || item.fileName.isEmpty) {
      return null;
    }

    try {
      return await _storage
          .ref()
          .child('Recorded')
          .child(item.ownerUid)
          .child(item.fileName)
          .getDownloadURL();
    } on FirebaseException catch (error) {
      if (error.code == 'object-not-found') {
        return null;
      }
      rethrow;
    }
  }

  static Future<void> approveVideo({
    required AdminVideoItem item,
    required String adminUid,
  }) async {
    final timestamp = FieldValue.serverTimestamp();
    await _firestore.doc(item.sourcePath).set({
      'visibilityStatus': 'public',
      'moderationStatus': 'approved',
      'aiReviewPending': false,
      'reviewedBy': adminUid,
      'reviewedAt': timestamp,
      'moderationUpdatedAt': timestamp,
      'updatedAt': timestamp,
    }, SetOptions(merge: true));

    await _queueRef
        .doc(queueItemId(contentType: 'video', sourcePath: item.sourcePath))
        .set({
          'status': 'approved',
          'reviewedBy': adminUid,
          'reviewedAt': timestamp,
          'updatedAt': timestamp,
        }, SetOptions(merge: true));

    await ReelsUserNotificationService.addModerationNotification(
      userId: item.ownerUid,
      contentType: 'video',
      action: 'approved',
      fileName: item.fileName,
      videoName: item.videoName,
      message: 'Your reel is now live and visible to other users.',
    );
  }

  static Future<void> hideVideo({
    required AdminVideoItem item,
    required String adminUid,
  }) async {
    final timestamp = FieldValue.serverTimestamp();
    await _firestore.doc(item.sourcePath).set({
      'visibilityStatus': 'hidden',
      'moderationStatus': 'blocked',
      'aiReviewPending': false,
      'reviewedBy': adminUid,
      'reviewedAt': timestamp,
      'moderationUpdatedAt': timestamp,
      'updatedAt': timestamp,
    }, SetOptions(merge: true));

    await _queueRef
        .doc(queueItemId(contentType: 'video', sourcePath: item.sourcePath))
        .set({
          'status': 'removed',
          'reviewedBy': adminUid,
          'reviewedAt': timestamp,
          'updatedAt': timestamp,
        }, SetOptions(merge: true));

    await ReelsUserNotificationService.addModerationNotification(
      userId: item.ownerUid,
      contentType: 'video',
      action: 'removed',
      fileName: item.fileName,
      videoName: item.videoName,
      message: 'An admin removed your reel from public view.',
    );
  }

  static Future<void> deleteVideo({
    required AdminVideoItem item,
    required String adminUid,
  }) async {
    final reelRef = _firestore.doc(item.sourcePath);

    try {
      await _storage
          .ref()
          .child('Recorded')
          .child(item.ownerUid)
          .child(item.fileName)
          .delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') {
        rethrow;
      }
    }

    await _deleteDocsInCollection(reelRef.collection('likes'));
    await _deleteDocsInCollection(reelRef.collection('comments'));
    await _deleteAdminNotificationsForSourcePath(item.sourcePath);

    try {
      await _queueRef
          .doc(queueItemId(contentType: 'video', sourcePath: item.sourcePath))
          .delete();
    } catch (_) {
      // Ignore missing queue items when deleting already-reviewed videos.
    }

    await ReelsUserNotificationService.addModerationNotification(
      userId: item.ownerUid,
      contentType: 'video',
      action: 'deleted',
      fileName: item.fileName,
      videoName: item.videoName,
      message: 'Your reel was permanently deleted by an admin.',
    );

    await reelRef.delete();
    await createAdminNotification(
      type: 'video_deleted',
      title: 'Video deleted by admin',
      message: '${item.videoName} was permanently removed from the platform.',
      severity: 'medium',
      metadata: <String, dynamic>{
        'target': 'admin_videos',
        'sourcePath': item.sourcePath,
        'ownerUid': item.ownerUid,
        'deletedBy': adminUid,
      },
    );
  }

  static Future<void> createAdminNotification({
    required String type,
    required String title,
    required String message,
    String severity = 'medium',
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    await _notificationRef.add({
      'type': type,
      'title': title,
      'message': message,
      'severity': severity,
      'isRead': false,
      'metadata': metadata,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<String> upsertModerationQueueItem({
    required String contentType,
    required String sourcePath,
    required String ownerUid,
    required String title,
    required String previewText,
    required String aiDecision,
    required String aiSummary,
    required List<String> categories,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    final queueId = queueItemId(
      contentType: contentType,
      sourcePath: sourcePath,
    );
    await _queueRef.doc(queueId).set({
      'contentType': contentType,
      'status': 'needs_review',
      'sourcePath': sourcePath,
      'ownerUid': ownerUid,
      'title': title,
      'previewText': previewText,
      'aiDecision': aiDecision,
      'aiSummary': aiSummary,
      'categories': categories,
      'metadata': metadata,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return queueId;
  }

  static Future<void> markNotificationRead(String notificationId) {
    return _notificationRef.doc(notificationId).set({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> publishAnnouncement({
    required String title,
    required String message,
    required String adminUid,
    Uint8List? imageBytes,
    String? imageFileName,
    String? imageContentType,
  }) async {
    final batch = _firestore.batch();
    final existingAnnouncements = await _announcementRef
        .where('isActive', isEqualTo: true)
        .get();
    for (final doc in existingAnnouncements.docs) {
      batch.set(doc.reference, {
        'isActive': false,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    final newAnnouncement = _announcementRef.doc();
    String? imageUrl;
    if (imageBytes != null) {
      imageUrl = await _uploadAnnouncementImage(
        bytes: imageBytes,
        announcementId: newAnnouncement.id,
        adminUid: adminUid,
        fileName: imageFileName ?? 'announcement_image.jpg',
        contentType: imageContentType ?? 'image/jpeg',
      );
    }
    batch.set(newAnnouncement, {
      'title': title.trim(),
      'message': message.trim(),
      'imageUrl': imageUrl ?? '',
      'isActive': true,
      'createdBy': adminUid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  static Future<void> updateAnnouncement({
    required String announcementId,
    required String title,
    required String message,
    Uint8List? imageBytes,
    String? imageFileName,
    String? imageContentType,
    bool removeImage = false,
  }) async {
    final snapshot = await _announcementRef.doc(announcementId).get();
    final existingData = snapshot.data() ?? const <String, dynamic>{};
    final existingImageUrl = (existingData['imageUrl'] as String?)?.trim();

    String? nextImageUrl = existingImageUrl?.isNotEmpty == true
        ? existingImageUrl
        : null;

    if (removeImage && nextImageUrl != null) {
      await _deleteAnnouncementImage(nextImageUrl);
      nextImageUrl = null;
    }

    if (imageBytes != null) {
      if (nextImageUrl != null) {
        await _deleteAnnouncementImage(nextImageUrl);
      }
      nextImageUrl = await _uploadAnnouncementImage(
        bytes: imageBytes,
        announcementId: announcementId,
        adminUid:
            (existingData['createdBy'] as String?)?.trim().isNotEmpty == true
            ? (existingData['createdBy'] as String).trim()
            : 'admin',
        fileName: imageFileName ?? 'announcement_image.jpg',
        contentType: imageContentType ?? 'image/jpeg',
      );
    }

    return _announcementRef.doc(announcementId).set({
      'title': title.trim(),
      'message': message.trim(),
      'imageUrl': nextImageUrl ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> deactivateAnnouncement(String announcementId) {
    return _announcementRef.doc(announcementId).set({
      'isActive': false,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> deleteAnnouncement(String announcementId) async {
    final snapshot = await _announcementRef.doc(announcementId).get();
    final data = snapshot.data() ?? const <String, dynamic>{};
    await _deleteAnnouncementImage((data['imageUrl'] as String?)?.trim());
    return _announcementRef.doc(announcementId).delete();
  }

  static Future<void> submitUserReport({
    required String reporterUid,
    required String contentType,
    required String targetPath,
    required String reason,
    required String contentOwnerUid,
    required String title,
    required String previewText,
    String? reporterDisplayName,
    String? reporterUsername,
    String? reporterEmail,
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    final normalizedReason = reason.trim();
    if (normalizedReason.isEmpty) {
      throw ArgumentError('A report reason is required.');
    }

    var resolvedDisplayName = reporterDisplayName?.trim() ?? '';
    var resolvedUsername = reporterUsername?.trim() ?? '';
    var resolvedEmail = reporterEmail?.trim() ?? '';

    if (resolvedDisplayName.isEmpty ||
        resolvedUsername.isEmpty ||
        resolvedEmail.isEmpty) {
      final reporterDoc = await _firestore
          .collection('users')
          .doc(reporterUid)
          .get();
      final reporterData = reporterDoc.data() ?? const <String, dynamic>{};
      resolvedDisplayName = resolvedDisplayName.isNotEmpty
          ? resolvedDisplayName
          : (reporterData['name'] as String?)?.trim().isNotEmpty == true
          ? (reporterData['name'] as String).trim()
          : (reporterData['displayName'] as String?)?.trim() ??
                (reporterData['username'] as String?)?.trim() ??
                'Unknown reporter';
      resolvedUsername = resolvedUsername.isNotEmpty
          ? resolvedUsername
          : (reporterData['username'] as String?)?.trim() ??
                _fallbackUsernameFromEmail(
                  (reporterData['email'] as String?)?.trim(),
                );
      resolvedEmail = resolvedEmail.isNotEmpty
          ? resolvedEmail
          : (reporterData['email'] as String?)?.trim() ?? '';
    }

    final normalizedUsername = resolvedUsername.startsWith('@')
        ? resolvedUsername.substring(1)
        : resolvedUsername;
    final reporterMetadata = <String, dynamic>{
      'reportReason': normalizedReason,
      'reporterUid': reporterUid,
      'reporterDisplayName': resolvedDisplayName,
      'reporterUsername': normalizedUsername,
      'reporterEmail': resolvedEmail,
      'hasUserReport': true,
      ...metadata,
    };
    final queueDocId = queueItemId(
      contentType: contentType,
      sourcePath: targetPath,
    );
    final existingQueueSnapshot = await _queueRef.doc(queueDocId).get();
    final existingQueueData =
        existingQueueSnapshot.data() ?? const <String, dynamic>{};
    final existingCategories = _stringListFrom(existingQueueData['categories']);
    final categories = <String>{
      ...existingCategories,
      'user_report',
    }.toList(growable: false);
    final existingSummary = (existingQueueData['aiSummary'] as String?)?.trim();
    final reportSummary = _buildUserReportSummary(
      reporterDisplayName: resolvedDisplayName,
      reporterUsername: normalizedUsername,
      reporterEmail: resolvedEmail,
      reason: normalizedReason,
    );
    final mergedSummary =
        existingSummary != null &&
            existingSummary.isNotEmpty &&
            !existingSummary.contains(reportSummary)
        ? '$existingSummary\n$reportSummary'
        : reportSummary;

    await _reportRef.add({
      'reporterUid': reporterUid,
      'reporterDisplayName': resolvedDisplayName,
      'reporterUsername': normalizedUsername,
      'reporterEmail': resolvedEmail,
      'contentType': contentType,
      'targetPath': targetPath,
      'contentOwnerUid': contentOwnerUid,
      'title': title.trim(),
      'previewText': previewText.trim(),
      'reason': normalizedReason,
      'metadata': reporterMetadata,
      'status': 'submitted',
      'createdAt': FieldValue.serverTimestamp(),
    });

    final queueId = await upsertModerationQueueItem(
      contentType: contentType,
      sourcePath: targetPath,
      ownerUid: contentOwnerUid,
      title: (existingQueueData['title'] as String?)?.trim().isNotEmpty == true
          ? (existingQueueData['title'] as String).trim()
          : title.trim(),
      previewText:
          (existingQueueData['previewText'] as String?)?.trim().isNotEmpty ==
              true
          ? (existingQueueData['previewText'] as String).trim()
          : previewText.trim(),
      aiDecision:
          (existingQueueData['aiDecision'] as String?)?.trim().isNotEmpty ==
              true
          ? (existingQueueData['aiDecision'] as String).trim()
          : 'user_report',
      aiSummary: mergedSummary,
      categories: categories,
      metadata: <String, dynamic>{
        ...(existingQueueData['metadata'] as Map<String, dynamic>? ??
            const <String, dynamic>{}),
        ...reporterMetadata,
      },
    );

    await createAdminNotification(
      type: 'user_report',
      title: 'New user report',
      message:
          '$resolvedDisplayName'
          '${normalizedUsername.isNotEmpty ? ' (@$normalizedUsername)' : ''}'
          '${resolvedEmail.isNotEmpty ? ' - $resolvedEmail' : ''}'
          ' reported this $contentType. Reason: $normalizedReason',
      severity: 'medium',
      metadata: {
        'target': 'admin_review',
        'queueId': queueId,
        'targetPath': targetPath,
        ...reporterMetadata,
      },
    );
  }

  static Future<void> approveQueueItem({
    required AdminQueueItem item,
    required String adminUid,
  }) async {
    final timestamp = FieldValue.serverTimestamp();
    if (item.contentType == 'video') {
      await _firestore.doc(item.sourcePath).set({
        'visibilityStatus': 'public',
        'moderationStatus': 'approved',
        'aiReviewPending': false,
        'reviewedBy': adminUid,
        'reviewedAt': timestamp,
        'moderationUpdatedAt': timestamp,
      }, SetOptions(merge: true));
    } else if (item.contentType == 'comment') {
      await _approveComment(item: item, adminUid: adminUid);
    }

    await _queueRef.doc(item.id).set({
      'status': 'approved',
      'reviewedBy': adminUid,
      'reviewedAt': timestamp,
      'updatedAt': timestamp,
    }, SetOptions(merge: true));

    await ReelsUserNotificationService.addModerationNotification(
      userId: item.ownerUid,
      contentType: item.contentType,
      action: 'approved',
      fileName: (item.metadata['fileName'] as String?)?.trim(),
      videoName:
          (item.metadata['videoName'] as String?)?.trim().isNotEmpty == true
          ? (item.metadata['videoName'] as String).trim()
          : item.contentType == 'video'
          ? item.title
          : null,
      commentText: item.contentType == 'comment' ? item.previewText : null,
      message: item.contentType == 'comment'
          ? 'Your comment passed review and is now public.'
          : 'Your reel passed review and is now public.',
    );
  }

  static Future<void> removeQueueItem({
    required AdminQueueItem item,
    required String adminUid,
  }) async {
    final timestamp = FieldValue.serverTimestamp();
    if (item.contentType == 'video') {
      await _firestore.doc(item.sourcePath).set({
        'visibilityStatus': 'hidden',
        'moderationStatus': 'blocked',
        'aiReviewPending': false,
        'reviewedBy': adminUid,
        'reviewedAt': timestamp,
        'moderationUpdatedAt': timestamp,
      }, SetOptions(merge: true));
    } else if (item.contentType == 'comment') {
      await _removeComment(item: item, adminUid: adminUid);
    }

    await _queueRef.doc(item.id).set({
      'status': 'removed',
      'reviewedBy': adminUid,
      'reviewedAt': timestamp,
      'updatedAt': timestamp,
    }, SetOptions(merge: true));

    await ReelsUserNotificationService.addModerationNotification(
      userId: item.ownerUid,
      contentType: item.contentType,
      action: 'removed',
      fileName: (item.metadata['fileName'] as String?)?.trim(),
      videoName:
          (item.metadata['videoName'] as String?)?.trim().isNotEmpty == true
          ? (item.metadata['videoName'] as String).trim()
          : item.contentType == 'video'
          ? item.title
          : null,
      commentText: item.contentType == 'comment' ? item.previewText : null,
      message: item.contentType == 'comment'
          ? 'Your comment was removed by an admin after review.'
          : 'Your reel was removed by an admin after review.',
    );
  }

  static Future<void> _approveComment({
    required AdminQueueItem item,
    required String adminUid,
  }) async {
    final commentRef = _firestore.doc(item.sourcePath);
    final reelRef = commentRef.parent.parent;
    if (reelRef == null) {
      return;
    }

    await _firestore.runTransaction((transaction) async {
      final commentSnap = await transaction.get(commentRef);
      final reelSnap = await transaction.get(reelRef);
      final commentData = commentSnap.data();
      if (commentData == null) {
        return;
      }
      final wasVisible = _isCommentVisible(commentData);
      final currentCount =
          (reelSnap.data()?['commentCount'] as num?)?.toInt() ?? 0;
      transaction.set(commentRef, {
        'visibilityStatus': 'public',
        'moderationStatus': 'approved',
        'reviewedBy': adminUid,
        'reviewedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (!wasVisible) {
        transaction.set(reelRef, {
          'commentCount': currentCount + 1,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    });
  }

  static Future<void> _removeComment({
    required AdminQueueItem item,
    required String adminUid,
  }) async {
    final commentRef = _firestore.doc(item.sourcePath);
    final reelRef = commentRef.parent.parent;
    if (reelRef == null) {
      return;
    }

    await _firestore.runTransaction((transaction) async {
      final commentSnap = await transaction.get(commentRef);
      final reelSnap = await transaction.get(reelRef);
      final commentData = commentSnap.data();
      if (commentData == null) {
        return;
      }
      final wasVisible = _isCommentVisible(commentData);
      final currentCount =
          (reelSnap.data()?['commentCount'] as num?)?.toInt() ?? 0;
      transaction.set(commentRef, {
        'visibilityStatus': 'hidden',
        'moderationStatus': 'removed',
        'reviewedBy': adminUid,
        'reviewedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (wasVisible && currentCount > 0) {
        transaction.set(reelRef, {
          'commentCount': currentCount - 1,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    });
  }

  static Future<void> createReviewAlert({
    required String contentType,
    required String title,
    required String message,
    required String sourcePath,
    required String ownerUid,
    required String aiDecision,
    required String aiSummary,
    required List<String> categories,
    String severity = 'high',
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    final queueId = await upsertModerationQueueItem(
      contentType: contentType,
      sourcePath: sourcePath,
      ownerUid: ownerUid,
      title: title,
      previewText: message,
      aiDecision: aiDecision,
      aiSummary: aiSummary,
      categories: categories,
      metadata: metadata,
    );

    await createAdminNotification(
      type: 'moderation_flag',
      title: 'Needs review: $title',
      message: message,
      severity: severity,
      metadata: {
        'target': 'admin_review',
        'queueId': queueId,
        'sourcePath': sourcePath,
        ...metadata,
      },
    );
  }

  static void logDashboardError(Object error) {
    debugPrint('Admin dashboard error: $error');
  }

  static String _buildUserReportSummary({
    required String reporterDisplayName,
    required String reporterUsername,
    required String reporterEmail,
    required String reason,
  }) {
    final reporterBits = <String>[
      if (reporterDisplayName.trim().isNotEmpty) reporterDisplayName.trim(),
      if (reporterUsername.trim().isNotEmpty)
        '@${reporterUsername.trim().replaceFirst('@', '')}',
      if (reporterEmail.trim().isNotEmpty) reporterEmail.trim(),
    ];
    final reporterLabel = reporterBits.isEmpty
        ? 'A user'
        : reporterBits.join(' | ');
    return 'User report from $reporterLabel. Reason: $reason';
  }

  static String _fallbackUsernameFromEmail(String? email) {
    final trimmed = email?.trim() ?? '';
    if (trimmed.isEmpty || !trimmed.contains('@')) {
      return '';
    }
    return trimmed.split('@').first.trim();
  }

  static bool _isCommentVisible(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) {
      return true;
    }

    final visibility =
        (data['visibilityStatus'] as String?)?.trim().toLowerCase() ?? 'public';
    final status =
        (data['moderationStatus'] as String?)?.trim().toLowerCase() ??
        'visible';

    return visibility != 'hidden' &&
        !const <String>{
          'blocked',
          'removed',
          'hidden',
          'needs_review',
        }.contains(status);
  }

  static bool _isVideoLive(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) {
      return false;
    }

    final visibility =
        (data['visibilityStatus'] as String?)?.trim().toLowerCase() ?? 'hidden';
    final status =
        (data['moderationStatus'] as String?)?.trim().toLowerCase() ??
        'pending_ai_review';

    return visibility != 'hidden' &&
        !const <String>{'blocked', 'rejected', 'removed'}.contains(status);
  }

  static DateTime? _dateTimeFromValue(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }

  static List<String> _stringListFrom(dynamic value) {
    if (value is Iterable) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }

  static Future<void> _deleteDocsInCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    final snapshot = await collection.get();
    for (final doc in snapshot.docs) {
      await doc.reference.delete();
    }
  }

  static Future<void> _deleteAdminNotificationsForSourcePath(
    String sourcePath,
  ) async {
    final snapshot = await _notificationRef
        .where('metadata.sourcePath', isEqualTo: sourcePath)
        .get();
    for (final doc in snapshot.docs) {
      await doc.reference.delete();
    }
  }
}
