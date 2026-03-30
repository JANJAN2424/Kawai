import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

enum AuthSignInMethod { emailPassword, google }

class ExistingAuthAccount {
  const ExistingAuthAccount({
    required this.email,
    required this.signInMethods,
    required this.existsInUsers,
    required this.existsInPendingUsers,
  });

  final String email;
  final List<String> signInMethods;
  final bool existsInUsers;
  final bool existsInPendingUsers;

  bool get supportsPassword => signInMethods.contains('password');
  bool get supportsGoogle => signInMethods.contains('google.com');
  bool get hasKnownAuthRecord => signInMethods.isNotEmpty;
  bool get isPendingVerification => existsInPendingUsers && supportsPassword;
  bool get exists => hasKnownAuthRecord || existsInUsers || existsInPendingUsers;

  bool blocksMethod(AuthSignInMethod method) {
    if (!exists) {
      return false;
    }

    return switch (method) {
      AuthSignInMethod.emailPassword => true,
      AuthSignInMethod.google =>
        !supportsGoogle && (supportsPassword || existsInUsers || existsInPendingUsers),
    };
  }

  String duplicateRegistrationMessage() {
    if (supportsGoogle && !supportsPassword) {
      return 'This email is already registered with Google Sign-In. Use Google to continue.';
    }
    if (isPendingVerification) {
      return 'This email is already registered and still waiting for verification. Check Gmail and finish verifying the account.';
    }
    if (supportsPassword && !supportsGoogle) {
      return 'This email is already registered. Sign in with your email and password instead of creating another account.';
    }
    if (supportsGoogle && supportsPassword) {
      return 'This email is already linked to an existing KamAI account. Sign in instead of registering again.';
    }
    if (existsInPendingUsers) {
      return 'This email already has a pending KamAI account. Finish the existing verification flow before registering again.';
    }
    return 'This email is already registered in KamAI. Sign in with the existing account instead of creating a duplicate.';
  }

  String blockedLoginMessage(AuthSignInMethod attemptedMethod) {
    if (attemptedMethod == AuthSignInMethod.emailPassword &&
        supportsGoogle &&
        !supportsPassword) {
      return 'This email is registered with Google Sign-In. Use the Google button to log in.';
    }
    if (attemptedMethod == AuthSignInMethod.google &&
        supportsPassword &&
        !supportsGoogle) {
      return 'This email is already registered with email and password. Log in with your password instead of Google Sign-In.';
    }
    if (attemptedMethod == AuthSignInMethod.google && existsInPendingUsers) {
      return 'This email already has a pending email/password account. Verify that account first, then log in normally.';
    }
    if (isPendingVerification) {
      return 'This account is still waiting for email verification. Check Gmail before logging in.';
    }
    return duplicateRegistrationMessage();
  }
}

class AuthAccountService {
  AuthAccountService._();

  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static String normalizeEmail(String rawEmail) {
    return rawEmail.trim().toLowerCase();
  }

  static Future<ExistingAuthAccount> inspectEmail(String rawEmail) async {
    final email = normalizeEmail(rawEmail);
    if (email.isEmpty) {
      return const ExistingAuthAccount(
        email: '',
        signInMethods: <String>[],
        existsInUsers: false,
        existsInPendingUsers: false,
      );
    }

    final results = await Future.wait<dynamic>([
      _loadSignInMethods(email),
      _existsInCollection('users', email),
      _existsInCollection('pending_users', email),
    ]);

    final methods = List<String>.from(results[0] as List<String>);
    final existsInUsers = results[1] as bool;
    final existsInPendingUsers = results[2] as bool;

    return ExistingAuthAccount(
      email: email,
      signInMethods: methods,
      existsInUsers: existsInUsers,
      existsInPendingUsers: existsInPendingUsers,
    );
  }

  static Future<List<String>> _loadSignInMethods(String email) async {
    try {
      final methods = await _auth.fetchSignInMethodsForEmail(email);
      return methods
          .map((method) => method.trim())
          .where((method) => method.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <String>[];
    }
  }

  static Future<bool> _existsInCollection(String collection, String email) async {
    try {
      final snapshot = await _firestore
          .collection(collection)
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      return snapshot.docs.isNotEmpty;
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        return false;
      }
      rethrow;
    }
  }
}
