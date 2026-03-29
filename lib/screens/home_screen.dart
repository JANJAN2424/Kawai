import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kamai/screens/reels.dart';
import 'package:kamai/learnscreens/Letters/letter.dart';
import 'package:kamai/learnscreens/numbers/number.dart';
import 'package:kamai/screens/camera_flashcard_screen.dart';
import 'package:kamai/screens/camera_recognition/ai_kam_screen.dart';
import 'package:kamai/screens/app_information_page.dart';
import 'package:kamai/screens/chatbot_screen.dart';
import 'package:kamai/screens/settings_page.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String userName = 'User';
  String userInitials = 'U';
  String? userPhotoUrl; // ← NEW: holds the Gmail/Google photo URL
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // ── Pull photo URL straight from the Auth user object ──────
        final photo = user.photoURL;

        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        if (doc.exists && doc.data() != null) {
          final name = doc.data()!['name'] ?? user.displayName ?? 'User';
          setState(() {
            userName = name;
            userInitials = _getInitials(name);
            userPhotoUrl = photo; // ← store it
            isLoading = false;
          });
        } else {
          // Firestore doc doesn't exist yet – fall back to Auth data
          final name = user.displayName ?? 'User';
          setState(() {
            userName = name;
            userInitials = _getInitials(name);
            userPhotoUrl = photo;
            isLoading = false;
          });
        }
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
      return parts[0][0].toUpperCase();
    }
    return 'U';
  }

  String _getTimeBasedGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Maayong buntag!';
    if (hour >= 12 && hour < 18) return 'Maayong hapon!';
    return 'Maayong gabie!';
  }

  String get _firstName {
    final parts = userName.trim().split(' ');
    return parts.isNotEmpty ? parts[0] : userName;
  }

  void _openAppInformation() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AppInformationPage()),
    );
  }

  // ignore: unused_element
  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00782B),
              foregroundColor: Colors.white,
            ),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    }
  }

  // ── Helper: builds the profile avatar shown in the bottom nav ───
  Widget _buildProfileAvatar() {
    final hasPhoto =
        !isLoading && userPhotoUrl != null && userPhotoUrl!.isNotEmpty;

    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child: hasPhoto
            // ── Google/Gmail profile picture ────────────────────
            ? Image.network(
                userPhotoUrl!,
                fit: BoxFit.cover,
                width: 56,
                height: 56,
                // While loading the network image, show a shimmer placeholder
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: const Color(0xFF005C20),
                    child: const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white54,
                          ),
                        ),
                      ),
                    ),
                  );
                },
                // On error fall back to initials
                errorBuilder: (_, __, ___) => _initialsAvatar(),
              )
            // ── No photo → show initials as before ──────────────
            : _initialsAvatar(),
      ),
    );
  }

  Widget _initialsAvatar() {
    return Container(
      color: const Color(0xFF005C20),
      child: Center(
        child: Text(
          isLoading ? 'U' : userInitials,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // ── bg.png background ────────────────────────────────────
          Positioned.fill(
            child: Image.asset(
              'assets/bg.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(color: Colors.grey[100]),
            ),
          ),

          // ── White overlay for readability ────────────────────────
          Positioned.fill(
            child: Container(color: Colors.white.withOpacity(0.40)),
          ),

          // ── All content ──────────────────────────────────────────
          SafeArea(
            child: Column(
              children: [
                // ── Header ────────────────────────────────────────
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Color(0xFF00782B),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(28),
                      bottomRight: Radius.circular(28),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: _openAppInformation,
                          tooltip: 'App information',
                          icon: const Icon(
                            Icons.info_outline_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const Expanded(
                          child: Column(
                            children: [
                              Text(
                                'KawAI',
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Dashboard',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 48),
                      ],
                    ),
                  ),
                ),

                // ── Scrollable body ────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                    child: Column(
                      children: [
                        // Welcome card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.92),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Image.asset(
                                'assets/hand.png',
                                width: 36,
                                height: 36,
                                errorBuilder: (_, __, ___) => const Text(
                                  '🖐',
                                  style: TextStyle(fontSize: 30),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isLoading
                                        ? 'Hi, User!'
                                        : 'Hi, $_firstName!',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF00782B),
                                    ),
                                  ),
                                  Text(
                                    _getTimeBasedGreeting(),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF00782B),
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        _bigButton(
                          icon: Icons.camera_alt_outlined,
                          label: 'AI Kam',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AIKamScreen(),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        _bigButton(
                          icon: Icons.movie_creation_outlined,
                          label: 'KawAI Reels',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ReelsPage(),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        const Text(
                          'Learn how to sign!',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF00782B),
                            shadows: [
                              Shadow(color: Colors.white, blurRadius: 8),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        _learnButton(
                          icon: Icons.camera_alt_outlined,
                          label: 'Camera Practice',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CameraFlashcardScreen(),
                            ),
                          ),
                        ),

                        const SizedBox(height: 10),

                        _learnButton(
                          mainText: '1 2 3',
                          label: 'Numbers',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const NumbersScreen(),
                            ),
                          ),
                        ),

                        const SizedBox(height: 10),

                        _learnButton(
                          mainText: 'ABC',
                          label: 'Letters',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LettersScreen(),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),

                // ── Bottom Nav Bar (green background) ─────────────
                Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFF00782B),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  padding: EdgeInsets.only(
                    left: 40,
                    right: 40,
                    top: 12,
                    bottom: MediaQuery.of(context).padding.bottom + 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Chat icon
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ChatbotScreen(),
                          ),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),

                      // ── Profile circle (center, raised) — now shows Gmail photo ──
                      GestureDetector(
                        onTap: () {},
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildProfileAvatar(), // ← replaced the old Container
                            const SizedBox(height: 4),
                            const Text(
                              'My Profile',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Settings icon
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SettingsPage(),
                          ),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Icon(
                            Icons.settings_outlined,
                            color: Colors.white,
                            size: 28,
                          ),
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
  }

  Widget _bigButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Container(
      width: double.infinity,
      height: 110,
      decoration: BoxDecoration(
        color: const Color(0xFF00782B),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00782B).withOpacity(0.4),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 36),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _learnButton({
    IconData? icon,
    String? mainText,
    required String label,
    required VoidCallback onTap,
  }) {
    return Container(
      width: double.infinity,
      height: 70,
      decoration: BoxDecoration(
        color: const Color(0xFF00782B),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00782B).withOpacity(0.35),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null)
                Icon(icon, color: Colors.white, size: 26)
              else
                Text(
                  mainText ?? '',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
