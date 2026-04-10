import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:kamai/firebase_options.dart';
import 'package:kamai/screens/admin_dashboard_screen.dart';
import 'package:kamai/screens/reels_notifications_page.dart';
import 'package:kamai/services/app_access_service.dart';

const AndroidNotificationChannel _kawaiNotificationChannel =
    AndroidNotificationChannel(
      'kamai_high_importance',
      'KamAI Alerts',
      description: 'Important KamAI updates and moderation alerts.',
      importance: Importance.high,
    );

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) {
  // Routing happens on the main isolate after the app is resumed.
}

class AppNotificationService {
  AppNotificationService._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static bool _initialized = false;
  static bool _localNotificationsInitialized = false;
  static Map<String, dynamic>? _pendingPayload;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _adminNotificationSubscription;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _reelsNotificationSubscription;
  static final Set<String> _seenAdminNotificationIds = <String>{};
  static final Set<String> _seenReelsNotificationIds = <String>{};
  static bool _adminNotificationStreamPrimed = false;
  static bool _reelsNotificationStreamPrimed = false;

  static Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await ensureLocalNotificationsInitialized();
      await _messaging.setAutoInitEnabled(true);
      await _messaging.requestPermission(alert: true, badge: true, sound: true);
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      FirebaseMessaging.onMessage.listen(showForegroundNotification);
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        _handlePayload(_payloadFromRemoteMessage(message));
      });

      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user == null) {
          unawaited(_syncAdminNotificationStream(user: null));
          unawaited(_syncReelsNotificationStream(user: null));
          return;
        }
        unawaited(syncCurrentUserToken());
        unawaited(_syncAdminNotificationStream(user: user));
        unawaited(_syncReelsNotificationStream(user: user));
      });
      _messaging.onTokenRefresh.listen((token) {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null || token.trim().isEmpty) {
          return;
        }
        unawaited(_storeToken(user.uid, token.trim()));
      });

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _pendingPayload = _payloadFromRemoteMessage(initialMessage);
      }

      final launchDetails = await _localNotifications
          .getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if (launchPayload != null && launchPayload.trim().isNotEmpty) {
        _pendingPayload = _payloadFromJson(launchPayload);
      }

      await syncCurrentUserToken();
      await _syncAdminNotificationStream();
      await _syncReelsNotificationStream();
      await flushPendingNavigation();
    } catch (_) {
      _initialized = false;
      rethrow;
    }
  }

  static Future<void> ensureLocalNotificationsInitialized() async {
    if (_localNotificationsInitialized) {
      return;
    }
    _localNotificationsInitialized = true;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/launcher_icon',
    );
    const iosSettings = DarwinInitializationSettings();
    const initializationSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null || payload.trim().isEmpty) {
          return;
        }
        _handlePayload(_payloadFromJson(payload));
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    final androidImplementation = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidImplementation?.createNotificationChannel(
      _kawaiNotificationChannel,
    );
    await androidImplementation?.requestNotificationsPermission();
  }

  static Future<void> showForegroundNotification(RemoteMessage message) async {
    final payload = _payloadFromRemoteMessage(message);
    final title =
        message.notification?.title ??
        (payload['title'] as String?)?.trim() ??
        'KamAI';
    final body =
        message.notification?.body ??
        (payload['body'] as String?)?.trim() ??
        'You have a new update.';

    await _showLocalNotification(
      id: message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch,
      title: title,
      body: body,
      payload: jsonEncode(payload),
    );
  }

  static Future<void> syncCurrentUserToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return;
    }

    final token = await _messaging.getToken();
    if (token == null || token.trim().isEmpty) {
      return;
    }

    await _storeToken(user.uid, token.trim());
  }

  static Future<void> flushPendingNavigation() async {
    final payload = _pendingPayload;
    if (payload == null) {
      return;
    }

    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      return;
    }

    _pendingPayload = null;
    _navigateFromPayload(navigator, payload);
  }

  static Future<void> _storeToken(String userId, String token) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('push_tokens')
        .doc(token)
        .set({
          'token': token,
          'platform': _platformName(),
          'updatedAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

    await _firestore.collection('users').doc(userId).set({
      'lastPushTokenSyncAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> _syncAdminNotificationStream({User? user}) async {
    await _adminNotificationSubscription?.cancel();
    _adminNotificationSubscription = null;
    _seenAdminNotificationIds.clear();
    _adminNotificationStreamPrimed = false;

    final currentUser = user ?? FirebaseAuth.instance.currentUser;
    if (currentUser == null ||
        !AppAccessService.isAdminEmail(currentUser.email)) {
      return;
    }

    _adminNotificationSubscription = _firestore
        .collection('admin_notifications')
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .listen((snapshot) {
          if (!_adminNotificationStreamPrimed) {
            _seenAdminNotificationIds.addAll(
              snapshot.docs.map((doc) => doc.id),
            );
            _adminNotificationStreamPrimed = true;
            return;
          }

          for (final doc in snapshot.docs.reversed) {
            if (!_seenAdminNotificationIds.add(doc.id)) {
              continue;
            }

            final data = doc.data();
            if (data['isRead'] == true) {
              continue;
            }

            unawaited(_showAdminAlertNotification(doc.id, data));
          }
        });
  }

  static Future<void> _syncReelsNotificationStream({User? user}) async {
    await _reelsNotificationSubscription?.cancel();
    _reelsNotificationSubscription = null;
    _seenReelsNotificationIds.clear();
    _reelsNotificationStreamPrimed = false;

    final currentUser = user ?? FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return;
    }

    _reelsNotificationSubscription = _firestore
        .collection('users')
        .doc(currentUser.uid)
        .collection('reels_notifications')
        .orderBy('createdAt', descending: true)
        .limit(30)
        .snapshots()
        .listen((snapshot) {
          if (!_reelsNotificationStreamPrimed) {
            _seenReelsNotificationIds.addAll(
              snapshot.docs.map((doc) => doc.id),
            );
            _reelsNotificationStreamPrimed = true;
            return;
          }

          for (final change in snapshot.docChanges) {
            if (change.type == DocumentChangeType.removed) {
              _seenReelsNotificationIds.remove(change.doc.id);
              continue;
            }

            if (change.type != DocumentChangeType.added) {
              continue;
            }

            if (!_seenReelsNotificationIds.add(change.doc.id)) {
              continue;
            }

            final data = change.doc.data();
            if (data == null || data['isRead'] == true) {
              continue;
            }

            unawaited(_showReelsActivityNotification(change.doc.id, data));
          }
        });
  }

  static Future<void> _showAdminAlertNotification(
    String notificationId,
    Map<String, dynamic> data,
  ) async {
    final metadata = Map<String, dynamic>.from(
      (data['metadata'] as Map?) ?? const <String, dynamic>{},
    );
    final title = (data['title'] as String?)?.trim();
    final message = (data['message'] as String?)?.trim();
    final payload = <String, dynamic>{
      'target': metadata['target']?.toString().trim().isNotEmpty == true
          ? metadata['target']
          : 'admin_alerts',
      'title': title ?? 'Admin alert',
      'body': message ?? 'A new moderation item needs attention.',
      'adminNotificationId': notificationId,
      ...metadata,
    };

    await _showLocalNotification(
      id: notificationId.hashCode,
      title: payload['title'] as String,
      body: payload['body'] as String,
      payload: jsonEncode(payload),
    );
  }

  static Future<void> _showReelsActivityNotification(
    String notificationId,
    Map<String, dynamic> data,
  ) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return;
    }

    final payload = <String, dynamic>{
      'target': 'reels_notifications',
      'title': _reelsNotificationTitle(data),
      'body': _reelsNotificationBody(data),
      'reelsNotificationId': notificationId,
      'ownerUid': currentUser.uid,
      'fileName': (data['fileName'] as String?)?.trim() ?? '',
      'videoName': (data['videoName'] as String?)?.trim() ?? '',
      'commentId': (data['commentId'] as String?)?.trim() ?? '',
      'commentText': (data['commentText'] as String?)?.trim() ?? '',
      'type': (data['type'] as String?)?.trim() ?? '',
    };

    await _showLocalNotification(
      id: notificationId.hashCode,
      title: payload['title'] as String,
      body: payload['body'] as String,
      payload: jsonEncode(payload),
    );
  }

  static Future<void> _showLocalNotification({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) {
    return _localNotifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'kamai_high_importance',
          'KamAI Alerts',
          channelDescription: 'Important KamAI updates and moderation alerts.',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }

  static void _handlePayload(Map<String, dynamic> payload) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      _pendingPayload = payload;
      return;
    }
    _navigateFromPayload(navigator, payload);
  }

  static void _navigateFromPayload(
    NavigatorState navigator,
    Map<String, dynamic> payload,
  ) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final target = _normalizedTarget(payload);

    if (target.startsWith('admin')) {
      if (currentUser == null) {
        navigator.pushNamedAndRemoveUntil('/landing', (route) => false);
        return;
      }

      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => AdminDashboardScreen(
            initialTabIndex: _adminTabIndexFromPayload(payload),
          ),
        ),
        (route) => false,
      );
      return;
    }

    if (target == 'reels_notifications') {
      if (currentUser == null) {
        navigator.pushNamedAndRemoveUntil('/landing', (route) => false);
        return;
      }

      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => ReelsNotificationsPage(userId: currentUser.uid),
        ),
        (route) => false,
      );
      return;
    }

    final fallbackRoute = currentUser == null ? '/landing' : '/dashboard';
    final route = switch (target) {
      'home' => '/home',
      'dashboard' => '/dashboard',
      'landing' => '/landing',
      _ => fallbackRoute,
    };

    navigator.pushNamedAndRemoveUntil(route, (route) => false);
  }

  static String _normalizedTarget(Map<String, dynamic> payload) {
    final target = payload['target']?.toString().trim().toLowerCase();
    if (target != null && target.isNotEmpty) {
      return target;
    }

    final route = payload['routeName']?.toString().trim().toLowerCase();
    if (route == '/admin') {
      return 'admin_overview';
    }
    if (route == '/home') {
      return 'home';
    }
    if (route == '/landing') {
      return 'landing';
    }
    if (route == '/dashboard') {
      return 'dashboard';
    }
    return '';
  }

  static String _reelsNotificationTitle(Map<String, dynamic> data) {
    final actorDisplayName = (data['actorDisplayName'] as String?)?.trim();
    final actorUsername = (data['actorUsername'] as String?)?.trim();
    final actor = actorDisplayName != null && actorDisplayName.isNotEmpty
        ? actorDisplayName
        : actorUsername != null && actorUsername.isNotEmpty
        ? '@$actorUsername'
        : 'Someone';
    final type = (data['type'] as String?)?.trim().toLowerCase() ?? 'like';
    final contentType =
        (data['contentType'] as String?)?.trim().toLowerCase() ?? '';
    final moderationAction =
        (data['moderationAction'] as String?)?.trim().toLowerCase() ?? '';

    return switch (type) {
      'follow' => '$actor started following you',
      'comment' => '$actor commented on your reel',
      'like' => '$actor liked your reel',
      'moderation' => switch (moderationAction) {
        'approved' =>
          contentType == 'comment'
              ? 'Your comment was approved'
              : 'Your reel was approved',
        'flagged' =>
          contentType == 'comment'
              ? 'Your comment needs review'
              : 'Your reel needs review',
        'deleted' =>
          contentType == 'comment'
              ? 'Your comment was deleted'
              : 'Your reel was deleted',
        'removed' =>
          contentType == 'comment'
              ? 'Your comment was removed'
              : 'Your reel was removed',
        _ => 'KawAI updated your content',
      },
      _ => 'KawAI update',
    };
  }

  static String _reelsNotificationBody(Map<String, dynamic> data) {
    final type = (data['type'] as String?)?.trim().toLowerCase() ?? 'like';
    final message = (data['message'] as String?)?.trim();
    final commentText = (data['commentText'] as String?)?.trim();
    final videoName = (data['videoName'] as String?)?.trim();
    final actorUsername = (data['actorUsername'] as String?)?.trim();

    if (type == 'moderation' && message != null && message.isNotEmpty) {
      return message;
    }
    if (type == 'comment' && commentText != null && commentText.isNotEmpty) {
      return commentText;
    }
    if (videoName != null && videoName.isNotEmpty) {
      return videoName;
    }
    if (type == 'follow' && actorUsername != null && actorUsername.isNotEmpty) {
      return '@$actorUsername';
    }
    return 'Open KamAI to view the latest reels activity.';
  }

  static int _adminTabIndexFromPayload(Map<String, dynamic> payload) {
    final explicitIndex = int.tryParse(
      payload['adminTabIndex']?.toString().trim() ?? '',
    );
    if (explicitIndex != null) {
      return explicitIndex.clamp(0, 4);
    }

    final tab = payload['tab']?.toString().trim().toLowerCase();
    switch (tab) {
      case 'videos':
        return 1;
      case 'review':
        return 2;
      case 'alerts':
        return 3;
      case 'announce':
      case 'announcements':
        return 4;
    }

    return switch (_normalizedTarget(payload)) {
      'admin_videos' => 1,
      'admin_review' => 2,
      'admin_alerts' => 3,
      'admin_announcements' => 4,
      _ => 0,
    };
  }

  static Map<String, dynamic> _payloadFromRemoteMessage(RemoteMessage message) {
    final payload = <String, dynamic>{...message.data};
    final title = message.notification?.title;
    final body = message.notification?.body;
    if (title != null && title.trim().isNotEmpty) {
      payload['title'] = title.trim();
    }
    if (body != null && body.trim().isNotEmpty) {
      payload['body'] = body.trim();
    }
    return payload;
  }

  static Map<String, dynamic> _payloadFromJson(String rawPayload) {
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {
      // Ignore invalid payloads and keep a safe fallback.
    }
    return const <String, dynamic>{};
  }

  static String _platformName() {
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }
}
