import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

enum AppUserRole { admin, user }

class AppAccessProfile {
  const AppAccessProfile({
    required this.role,
    required this.email,
    required this.dashboardRoute,
  });

  final AppUserRole role;
  final String? email;
  final String dashboardRoute;

  bool get isAdmin => role == AppUserRole.admin;
}

class AppAccessService {
  AppAccessService._();

  static const String adminEmail = 'thesisgane@gmail.com';
  static const Duration _accessSyncTimeout = Duration(seconds: 3);

  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static bool isAdminEmail(String? email) {
    return email?.trim().toLowerCase() == adminEmail;
  }

  static AppAccessProfile localAccessProfile({User? user}) {
    final currentUser = user ?? _auth.currentUser;
    final normalizedEmail = currentUser?.email?.trim().toLowerCase();
    final isAdmin = isAdminEmail(normalizedEmail);

    return AppAccessProfile(
      role: isAdmin ? AppUserRole.admin : AppUserRole.user,
      email: normalizedEmail,
      dashboardRoute: isAdmin ? '/admin' : '/home',
    );
  }

  static Future<AppAccessProfile> ensureCurrentUserAccess({User? user}) async {
    final currentUser = user ?? _auth.currentUser;
    final normalizedEmail = currentUser?.email?.trim().toLowerCase();
    final isAdmin = isAdminEmail(normalizedEmail);

    if (currentUser == null) {
      return localAccessProfile(user: currentUser);
    }

    final userRef = _firestore.collection('users').doc(currentUser.uid);
    Map<String, dynamic> data = <String, dynamic>{};
    try {
      final snapshot = await userRef.get().timeout(_accessSyncTimeout);
      data = snapshot.data() ?? <String, dynamic>{};
    } on Exception catch (error) {
      debugPrint(
        'Falling back to local access profile for ${currentUser.uid} during read sync: $error',
      );
    }

    final nextUserTypes = isAdmin
        ? const <String>['Administrator']
        : _sanitizeUserTypes(data['userTypes']);
    final patch = <String, dynamic>{
      'email': normalizedEmail ?? currentUser.email ?? '',
      'emailLowercase': normalizedEmail ?? currentUser.email ?? '',
      'appRole': isAdmin ? 'admin' : 'user',
      'roleLabel': isAdmin ? 'Administrator' : 'KamAI User',
      'lastRoleSyncAt': FieldValue.serverTimestamp(),
    };

    if (isAdmin) {
      patch['userTypes'] = nextUserTypes;
      patch['userType'] = 'Administrator';
      patch['isAdmin'] = true;
      patch['adminEmail'] = adminEmail;
    } else {
      patch['isAdmin'] = false;
      if (nextUserTypes.isNotEmpty) {
        patch['userTypes'] = nextUserTypes;
      }
      final singularRole = (data['userType'] as String?)?.trim();
      if (singularRole == null || singularRole == 'Administrator') {
        patch['userType'] = 'Person wanting to learn';
      }
    }

    try {
      await userRef
          .set(patch, SetOptions(merge: true))
          .timeout(_accessSyncTimeout);
    } on Exception catch (error) {
      debugPrint(
        'Skipping user profile write during access sync for ${currentUser.uid}: $error',
      );
    }

    return localAccessProfile(user: currentUser);
  }

  static List<String> seedUserTypesForEmail(
    String? email, {
    List<String> fallback = const <String>[],
  }) {
    if (isAdminEmail(email)) {
      return const <String>['Administrator'];
    }
    final sanitized = _sanitizeUserTypes(fallback);
    return sanitized.isEmpty
        ? const <String>['Person wanting to learn']
        : sanitized;
  }

  static String seedRoleLabelForEmail(String? email) {
    return isAdminEmail(email) ? 'Administrator' : 'KamAI User';
  }

  static List<String> _sanitizeUserTypes(dynamic rawValue) {
    if (rawValue is Iterable) {
      final values = rawValue
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty && item != 'Administrator')
          .toSet()
          .toList(growable: false);
      return values;
    }
    return const <String>[];
  }
}
