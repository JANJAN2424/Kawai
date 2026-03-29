import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthSessionService {
  AuthSessionService._();

  static const String _googleWebClientId =
      '730584972686-97ommo7mr4su68a00hgir3kub09dft3k.apps.googleusercontent.com';

  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email'],
    serverClientId: _googleWebClientId,
  );

  static Future<void> clearGoogleAccountSelection() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Ignore Google sign-out errors so login can still continue.
    }
  }

  static Future<GoogleSignInAccount?> promptGoogleAccountSelection() async {
    await clearGoogleAccountSelection();
    return _googleSignIn.signIn();
  }

  static Future<void> signOutEverywhere() async {
    try {
      if (await _googleSignIn.isSignedIn()) {
        await _googleSignIn.disconnect();
      }
    } catch (_) {
      // Some platforms throw when disconnect is called without an active
      // Google session, so we fall back to a regular sign-out below.
    }

    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Ignore Google sign-out errors and continue clearing Firebase auth.
    }

    await FirebaseAuth.instance.signOut();
  }
}
