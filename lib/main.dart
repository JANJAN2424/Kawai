import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:media_kit/media_kit.dart';

import 'package:kamai/screens/landing_page.dart';
import 'package:kamai/screens/login_page.dart';
import 'package:kamai/screens/register_page.dart';
import 'package:kamai/screens/home_screen.dart';
import 'firebase_options.dart';

// // CLOUDINARY CONFIG
// const String cloudName = "RecordedVideos";
// const String uploadPreset = "Recorded";
// const String apiKey = "766666273914491";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Silences "No AppCheckProvider installed" warning during development.
  // Switch to PlayIntegrity (Android) / DeviceCheck (iOS) before releasing.
  await FirebaseAppCheck.instance.activate(
    androidProvider: AndroidProvider.debug,
    appleProvider: AppleProvider.debug,
  );

  MediaKit.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'KamAI',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2B8A8A)),
        useMaterial3: true,
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2B8A8A),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const AuthWrapper(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/home': (context) => const HomeScreen(),
        '/landing': (context) => const LandingPage(),
      },
      onUnknownRoute: (settings) {
        return MaterialPageRoute(
          builder: (context) => const AuthWrapper(),
        );
      },
    );
  }
}

/// AuthWrapper listens to Firebase auth state.
/// - If the stream says user is null  → LandingPage
/// - If the stream says user is logged in → HomeScreen
/// This fires every time signOut() is called, including after hot reload.
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      // authStateChanges fires on: sign-in, sign-out, token refresh
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {

        // ── Still connecting to Firebase ──────────────────────────
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFF00782B),
            body: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          );
        }

        // ── User is signed in AND email is verified ───────────────
        if (snapshot.hasData &&
            snapshot.data != null &&
            snapshot.data!.emailVerified) {
          return const HomeScreen();
        }

        // ── No user (signed out) or not verified → Landing ────────
        return const LandingPage();
      },
    );
  }
}