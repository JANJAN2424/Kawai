import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:kamai/screens/admin_dashboard_screen.dart';
import 'package:kamai/screens/dashboard_router_screen.dart';
import 'package:kamai/screens/home_screen.dart';
import 'package:kamai/screens/landing_page.dart';
import 'package:kamai/screens/login_page.dart';
import 'package:kamai/screens/register_page.dart';
import 'package:kamai/services/app_notification_service.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'package:media_kit/media_kit.dart';

import 'firebase_options.dart';

// // CLOUDINARY CONFIG
// const String cloudName = "RecordedVideos";
// const String uploadPreset = "Recorded";
// const String apiKey = "766666273914491";

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  MediaKit.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    unawaited(_warmUpServices());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(AppNotificationService.flushPendingNavigation());
    });
  }

  Future<void> _warmUpServices() async {
    try {
      // Keep App Check off the critical launch path so the UI can render
      // immediately, even when connectivity is slow or unavailable.
      await FirebaseAppCheck.instance.activate(
        androidProvider: AndroidProvider.debug,
        appleProvider: AppleProvider.debug,
      );
    } catch (error) {
      debugPrint('App Check warm-up skipped: $error');
    }

    try {
      await AppNotificationService.initialize();
      await AppNotificationService.flushPendingNavigation();
    } catch (error) {
      debugPrint('Notification warm-up skipped: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'KamAI',
      theme: KawAITheme.build(),
      navigatorKey: AppNotificationService.navigatorKey,
      initialRoute: '/',
      routes: {
        '/': (context) => const AuthWrapper(),
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/home': (context) => const HomeScreen(),
        '/dashboard': (context) => const DashboardRouterScreen(),
        '/admin': (context) => const AdminDashboardScreen(),
        '/landing': (context) => const LandingPage(),
      },
      onUnknownRoute: (settings) {
        return MaterialPageRoute(builder: (context) => const AuthWrapper());
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      initialData: FirebaseAuth.instance.currentUser,
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        final user = snapshot.data ?? FirebaseAuth.instance.currentUser;
        if (user != null && user.emailVerified) {
          return DashboardRouterScreen(user: user);
        }

        return const LandingPage();
      },
    );
  }
}
