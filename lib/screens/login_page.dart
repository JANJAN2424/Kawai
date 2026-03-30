import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kamai/services/auth_account_service.dart';
import 'package:kamai/services/auth_session_service.dart';
import 'package:kamai/services/app_access_service.dart';
import 'package:kamai/screens/register_page.dart';
import 'package:kamai/theme/kawai_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _isGoogleLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final email = AuthAccountService.normalizeEmail(_emailController.text);
    setState(() => _isLoading = true);

    try {
      final existingAccount = await AuthAccountService.inspectEmail(email);
      if (existingAccount.blocksMethod(AuthSignInMethod.emailPassword)) {
        throw FirebaseAuthException(
          code: 'account-exists-with-different-credential',
          message: existingAccount.blockedLoginMessage(
            AuthSignInMethod.emailPassword,
          ),
        );
      }

      debugPrint('Attempting login for: $email');

      final userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: _passwordController.text,
      );

      debugPrint('Login successful! User ID: ${userCredential.user?.uid}');
      debugPrint('Email verified: ${userCredential.user?.emailVerified}');

      if (userCredential.user?.emailVerified == false) {
        debugPrint('Email not verified. Signing out...');
        await FirebaseAuth.instance.signOut();

        if (!mounted) {
          return;
        }
        _showEmailNotVerifiedDialog(userCredential.user);
        setState(() => _isLoading = false);
        return;
      }

      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userCredential.user!.uid)
            .set({
              'email': email,
              'emailLowercase': email,
              'authProvider': 'password',
              'lastLoginDate': FieldValue.serverTimestamp(),
              'lastUpdated': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') {
          rethrow;
        }
        debugPrint('Skipping login profile sync for ${userCredential.user!.uid}: ${error.code}');
      }
      await AppAccessService.ensureCurrentUserAccess(user: userCredential.user);
      if (!mounted) {
        return;
      }
      Navigator.pushReplacementNamed(context, '/dashboard');
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth Error: ${e.code} - ${e.message}');

      String errorMessage;
      switch (e.code) {
        case 'user-not-found':
          errorMessage = 'No account found with this email';
          break;
        case 'wrong-password':
          errorMessage = 'Incorrect password';
          break;
        case 'invalid-email':
          errorMessage = 'Invalid email format';
          break;
        case 'user-disabled':
          errorMessage = 'This account has been disabled';
          break;
        case 'too-many-requests':
          errorMessage = 'Too many login attempts. Please try again later';
          break;
        case 'invalid-credential':
          errorMessage = 'Invalid email or password';
          break;
        case 'account-exists-with-different-credential':
          errorMessage =
              e.message ??
              'This email uses a different sign-in method. Use the matching login option.';
          break;
        default:
          errorMessage = e.message ?? 'Login failed';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('Unexpected error during login: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An unexpected error occurred: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showEmailNotVerifiedDialog(User? user) {

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: KawAIColors.gold, size: 28),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Email Not Verified',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: KawAIColors.deepTeal,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Please verify your email before logging in.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KawAIColors.cream.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: KawAIColors.gold.withOpacity(0.3)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Steps to verify:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      '1. Check your Gmail inbox\n'
                      '2. Open the verification email\n'
                      '3. Click the verification link\n'
                      '4. Return here to log in',
                      style: TextStyle(fontSize: 12, height: 1.5),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Check spam folder if not in inbox',
                      style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                try {
                  debugPrint(
                    'Resending verification email to: ${user?.email}',
                  ); // ✅
                  await user?.sendEmailVerification();
                  debugPrint('Verification email resent successfully'); // ✅

                  if (context.mounted) {
                    // ✅ Fix: context.mounted inside dialog
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Verification email sent! Please check your Gmail.',
                        ),
                        backgroundColor: KawAIColors.deepTeal,
                        duration: Duration(seconds: 4),
                      ),
                    );
                  }
                } catch (e) {
                  debugPrint('Error resending verification email: $e'); // ✅
                  if (context.mounted) {
                    // ✅ Fix: context.mounted inside dialog
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to send email: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              child: const Text(
                'RESEND EMAIL',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: KawAIColors.deepTeal,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'OK',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: KawAIColors.deepTeal,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _isGoogleLoading = true);

    try {
      final googleUser = await AuthSessionService.promptGoogleAccountSelection();

      if (googleUser == null) {
        debugPrint('Google sign-in cancelled by user');
        setState(() => _isGoogleLoading = false);
        return;
      }

      final email = AuthAccountService.normalizeEmail(googleUser.email);
      final existingAccount = await AuthAccountService.inspectEmail(email);
      if (existingAccount.blocksMethod(AuthSignInMethod.google)) {
        await AuthSessionService.clearGoogleAccountSelection();
        throw FirebaseAuthException(
          code: 'account-exists-with-different-credential',
          message: existingAccount.blockedLoginMessage(AuthSignInMethod.google),
        );
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );

      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(userCredential.user!.uid)
            .get();

        if (!userDoc.exists) {
          final seededUserTypes = AppAccessService.seedUserTypesForEmail(email);
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userCredential.user!.uid)
              .set({
                'name': userCredential.user!.displayName ?? 'Google User',
                'email': email,
                'emailLowercase': email,
                'username': email.split('@')[0].toLowerCase(),
                'profileImageUrl': userCredential.user!.photoURL ?? '',
                'authProvider': 'google',
                'verified': true,
                'isActive': true,
                'accountStatus': 'active',
                'createdAt': FieldValue.serverTimestamp(),
                'lastUpdated': FieldValue.serverTimestamp(),
                'userType': seededUserTypes.first,
                'userTypes': seededUserTypes,
                'appRole': AppAccessService.isAdminEmail(email) ? 'admin' : 'user',
                'roleLabel': AppAccessService.seedRoleLabelForEmail(email),
                'languagePreference': 'Filipino Sign Language (FSL)',
                'gender': 'Other',
                'dateOfBirth': '',
                'phoneNumber': '',
                'address': '',
                'region': 'NCR',
                'bio': '',
                'profileComplete': false,
                'lessonsCompleted': 0,
                'quizzesCompleted': 0,
                'totalScore': 0,
                'learningStreak': 0,
                'lastLoginDate': FieldValue.serverTimestamp(),
                'notificationsEnabled': true,
                'darkModeEnabled': false,
                'soundEnabled': true,
                'level': 'Beginner',
                'badges': [],
                'achievements': [],
              });
        } else {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(userCredential.user!.uid)
              .set({
                'email': email,
                'emailLowercase': email,
                'authProvider': 'google',
                'lastLoginDate': FieldValue.serverTimestamp(),
                'lastUpdated': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));
        }
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') {
          rethrow;
        }
        debugPrint('Skipping Google profile sync for ${userCredential.user!.uid}: ${error.code}');
      }

      await AppAccessService.ensureCurrentUserAccess(user: userCredential.user);

      if (!mounted) {
        return;
      }
      Navigator.pushReplacementNamed(context, '/dashboard');
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth Error: ${e.code} - ${e.message}');

      String errorMessage;
      switch (e.code) {
        case 'account-exists-with-different-credential':
          errorMessage =
              e.message ??
              'An account already exists with this email using a different sign-in method';
          break;
        case 'invalid-credential':
          errorMessage = 'The credential is malformed or expired';
          break;
        case 'operation-not-allowed':
          errorMessage = 'Google sign-in is not enabled';
          break;
        case 'user-disabled':
          errorMessage = 'This user has been disabled';
          break;
        case 'user-not-found':
          errorMessage = 'No user found';
          break;
        default:
          errorMessage = e.message ?? 'Google sign-in failed';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('Unexpected error during Google sign-in: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('An unexpected error occurred: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  @override

  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: KawAIGradients.appBackground),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32.0),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo
                    Image.asset(
                      'assets/icon.png',
                      height: 100,
                      width: 100,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 100,
                          width: 100,
                          decoration: BoxDecoration(
                            color: KawAIColors.deepTeal.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(
                            Icons.sign_language_rounded,
                            size: 60,
                            color: KawAIColors.softGold,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),

                    // Email Field
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          labelStyle: TextStyle(color: KawAIColors.mutedInk),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your email';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Password Field
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          labelStyle: const TextStyle(
                            color: KawAIColors.mutedInk,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: KawAIColors.mutedInk,
                            ),
                            onPressed: () {
                              setState(
                                () => _obscurePassword = !_obscurePassword,
                              );
                            },
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your password';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Login Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _handleLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: KawAIColors.deepTeal,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Login',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Divider
                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: KawAIColors.deepTeal.withOpacity(0.28),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            "Don't have an account?",
                            style: TextStyle(
                              color: KawAIColors.deepTeal.withOpacity(0.8),
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: KawAIColors.deepTeal.withOpacity(0.28),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Continue with Google Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isGoogleLoading
                            ? null
                            : _handleGoogleSignIn,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.95),
                          foregroundColor: KawAIColors.ink,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        icon: _isGoogleLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: KawAIColors.deepTeal,
                                ),
                              )
                            : Image.asset(
                                'assets/google.png',
                                height: 24,
                                width: 24,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Icon(
                                    Icons.g_mobiledata,
                                    size: 24,
                                    color: KawAIColors.deepTeal,
                                  );
                                },
                              ),
                        label: Text(
                          _isGoogleLoading
                              ? 'Signing in...'
                              : 'Continue with Google',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Signup using Email Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const RegisterScreen(),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: KawAIColors.gold,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.email, size: 20),
                        label: const Text(
                          'Signup using email',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
