import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kamai/learnscreens/Colors/color.dart';
import 'package:kamai/learnscreens/Days/days.dart';
import 'package:kamai/learnscreens/Letters/letter.dart';
import 'package:kamai/learnscreens/Months/months.dart';
import 'package:kamai/learnscreens/WH_QUESTIONS/wh.dart';
import 'package:kamai/learnscreens/numbers/number.dart';
import 'package:kamai/screens/app_information_page.dart';
import 'package:kamai/screens/camera_flashcard_screen.dart';
import 'package:kamai/screens/camera_recognition/ai_kam_screen.dart';
import 'package:kamai/screens/chatbot_screen.dart';
import 'package:kamai/screens/reels.dart';
import 'package:kamai/screens/settings_page.dart';
import 'package:kamai/services/admin_content_service.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'package:kamai/widgets/announcement_message_view.dart';

enum _GetStartedAction { startLearning, openChatbot }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const String _getStartedGuideSeenField = 'hasSeenGetStartedGuide';

  late final AnimationController _entranceController;

  String _userName = 'Learner';
  String _userInitials = 'L';
  String? _userPhotoUrl;
  bool _isLoadingUser = true;
  bool _hasHandledStartupDialogs = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _loadUserData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_runStartupDialogs());
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        if (!mounted) return;
        setState(() => _isLoadingUser = false);
        return;
      }

      final fallbackName = currentUser.displayName?.trim().isNotEmpty == true
          ? currentUser.displayName!.trim()
          : 'Learner';
      final fallbackPhotoUrl = currentUser.photoURL?.trim();

      if (mounted) {
        setState(() {
          _userName = fallbackName;
          _userInitials = _getInitials(fallbackName);
          _userPhotoUrl = fallbackPhotoUrl;
        });
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get()
          .timeout(const Duration(seconds: 2));

      final data = userDoc.data() ?? <String, dynamic>{};
      final displayName = (data['name'] as String?)?.trim().isNotEmpty == true
          ? (data['name'] as String).trim()
          : (data['displayName'] as String?)?.trim().isNotEmpty == true
          ? (data['displayName'] as String).trim()
          : (data['fullName'] as String?)?.trim().isNotEmpty == true
          ? (data['fullName'] as String).trim()
          : (data['username'] as String?)?.trim().isNotEmpty == true
          ? (data['username'] as String).trim()
          : (currentUser.displayName?.trim().isNotEmpty == true
                ? currentUser.displayName!.trim()
                : 'Learner');

      final photoUrl = (data['photoUrl'] as String?)?.trim().isNotEmpty == true
          ? (data['photoUrl'] as String).trim()
          : (data['profileImageUrl'] as String?)?.trim().isNotEmpty == true
          ? (data['profileImageUrl'] as String).trim()
          : (data['avatarUrl'] as String?)?.trim().isNotEmpty == true
          ? (data['avatarUrl'] as String).trim()
          : currentUser.photoURL?.trim();

      if (!mounted) return;
      setState(() {
        _userName = displayName;
        _userInitials = _getInitials(displayName);
        _userPhotoUrl = photoUrl;
        _isLoadingUser = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingUser = false);
    }
  }

  String _getInitials(String value) {
    final parts = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (parts.isNotEmpty) {
      return parts[0][0].toUpperCase();
    }
    return 'K';
  }

  Future<void> _runStartupDialogs() async {
    if (_hasHandledStartupDialogs) {
      return;
    }
    _hasHandledStartupDialogs = true;

    await _showGetStartedGuideIfNeeded();
    if (!mounted) {
      return;
    }
    await _showAnnouncementIfNeeded();
  }

  Future<void> _showGetStartedGuideIfNeeded() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return;
    }

    final userRef = FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser.uid);

    try {
      final userDoc = await userRef.get().timeout(const Duration(seconds: 2));
      final data = userDoc.data() ?? <String, dynamic>{};
      if (!mounted || data[_getStartedGuideSeenField] == true) {
        return;
      }

      final action = await showDialog<_GetStartedAction>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _GetStartedGuideDialog(
          firstName: _isLoadingUser ? 'Learner' : _firstName,
        ),
      );

      if (action == null) {
        return;
      }

      await userRef
          .set({
            _getStartedGuideSeenField: true,
            'getStartedGuideSeenAt': FieldValue.serverTimestamp(),
            'lastUpdated': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true))
          .timeout(const Duration(seconds: 2));

      if (!mounted) {
        return;
      }
      if (action == _GetStartedAction.openChatbot) {
        await _pushPage(const ChatbotScreen());
      }
    } catch (error) {
      debugPrint('Skipping get started guide while unavailable: $error');
    }
  }

  Future<void> _showAnnouncementIfNeeded() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return;
    }

    try {
      final announcement =
          await AdminContentService.loadLatestActiveAnnouncementForUser(
            userId: currentUser.uid,
          ).timeout(const Duration(seconds: 2));
      if (!mounted || announcement == null || !announcement.isActive) {
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: KawAIColors.cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            announcement.title,
            style: const TextStyle(
              color: KawAIColors.deepTeal,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (announcement.imageUrl?.trim().isNotEmpty == true) ...[
                    _HomeAnnouncementImage(
                      imageUrl: announcement.imageUrl!.trim(),
                    ),
                    const SizedBox(height: 12),
                  ],
                  AnnouncementMessageView(
                    message: announcement.message,
                    textStyle: const TextStyle(color: KawAIColors.ink),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );

      await AdminContentService.markAnnouncementSeen(
        userId: currentUser.uid,
        announcementId: announcement.id,
      ).timeout(const Duration(seconds: 2));
    } catch (error) {
      debugPrint('Skipping announcement check while offline: $error');
    }
  }

  String _getTimeBasedGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Maayong buntag!';
    if (hour >= 12 && hour < 18) return 'Maayong hapon!';
    return 'Maayong gabie!';
  }

  String get _firstName {
    final parts = _userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    return parts.isEmpty ? _userName : parts.first;
  }

  Future<void> _pushPage(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Widget _buildEntrance({
    required double begin,
    required double end,
    required Widget child,
  }) {
    final animation = CurvedAnimation(
      parent: _entranceController,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );

    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, animatedChild) {
        final value = animation.value;
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 22),
            child: animatedChild,
          ),
        );
      },
    );
  }

  Widget _buildProfileAvatar({double size = 62}) {
    final hasPhoto =
        !_isLoadingUser &&
        _userPhotoUrl != null &&
        _userPhotoUrl!.trim().isNotEmpty;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: KawAIColors.deepTeal, width: 4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.14),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipOval(
        child: hasPhoto
            ? Image.network(
                _userPhotoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _buildInitialsAvatar(),
              )
            : _buildInitialsAvatar(),
      ),
    );
  }

  Widget _buildInitialsAvatar() {
    return Container(
      color: const Color(0xFF123D4A),
      alignment: Alignment.center,
      child: Text(
        _isLoadingUser ? 'K' : _userInitials,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final width = mediaQuery.size.width;
    final height = mediaQuery.size.height;
    final bottomInset = mediaQuery.padding.bottom;
    final compactPhone = width < 390 || height < 780;
    final veryCompactPhone = width < 340 || height < 700;
    final horizontalPadding = width < 360 ? 12.0 : width < 430 ? 14.0 : 18.0;
    final sectionSpacing = compactPhone ? 14.0 : 18.0;
    final dockReservedSpace =
        (veryCompactPhone ? 118.0 : compactPhone ? 126.0 : 144.0) +
        bottomInset;
    final dockBottomOffset = (compactPhone ? 8.0 : 12.0) + (bottomInset * 0.18);

    const features = [
      _FeatureCardData(
        title: 'AI Kam',
        subtitle: 'AI-guided sign recognition',
        buttonLabel: 'Start Scanning',
        buttonIcon: Icons.camera_alt_rounded,
        artwork: _CameraArtwork(),
      ),
      _FeatureCardData(
        title: 'KawAI Reels',
        subtitle: 'Short sign lessons and reels',
        buttonLabel: 'Watch Now',
        buttonIcon: Icons.play_arrow_rounded,
        artwork: _ReelsArtwork(),
      ),
    ];

    const lessons = [
      _LessonCardData(
        title: 'Flashcards Quiz',
        subtitle: 'Master your technique',
        artwork: _MiniCameraArtwork(),
      ),
      _LessonCardData(
        title: 'Months',
        subtitle: 'Study month signs',
        artwork: _MonthsArtwork(),
      ),
      _LessonCardData(
        title: 'Days',
        subtitle: 'Learn day signs',
        artwork: _DaysArtwork(),
      ),
      _LessonCardData(
        title: 'Numbers Hub',
        subtitle: 'Let\'s learn numbers',
        artwork: _NumbersArtwork(),
      ),
      _LessonCardData(
        title: 'Letters Lab',
        subtitle: 'Dive into the alphabet',
        artwork: _LettersArtwork(),
      ),
      _LessonCardData(
        title: 'Colors Corner',
        subtitle: 'Learn sign colors',
        artwork: _ColorsArtwork(),
      ),
      _LessonCardData(
        title: 'WH Questions',
        subtitle: 'Practice question words',
        artwork: _WhQuestionsArtwork(),
      ),
      _LessonCardData(
        title: 'System Info',
        subtitle: 'App overview & workflow',
        artwork: _SystemInfoArtwork(),
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/bg.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Container(color: const Color(0xFFF3F1EA)),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                12,
                horizontalPadding,
                dockReservedSpace,
              ),
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  _buildEntrance(
                    begin: 0.0,
                    end: 0.3,
                    child: _HeaderSection(
                      firstName: _isLoadingUser ? 'Learner' : _firstName,
                      greeting: _getTimeBasedGreeting(),
                      compact: compactPhone,
                    ),
                  ),
                  SizedBox(height: sectionSpacing),
                  _buildEntrance(
                    begin: 0.18,
                    end: 0.52,
                    child: _FeatureGrid(
                      items: features,
                      onTap: (index) {
                        if (index == 0) {
                          _pushPage(const AIKamScreen());
                        } else {
                          _pushPage(const ReelsPage());
                        }
                      },
                    ),
                  ),
                  SizedBox(height: sectionSpacing),
                  _buildEntrance(
                    begin: 0.36,
                    end: 0.8,
                    child: _LessonSection(
                      items: lessons,
                      onTap: (index) {
                        switch (index) {
                          case 0:
                            _pushPage(const CameraFlashcardScreen());
                            break;
                          case 1:
                            _pushPage(const MonthsScreen());
                            break;
                          case 2:
                            _pushPage(const DaysScreen());
                            break;
                          case 3:
                            _pushPage(const NumbersScreen());
                            break;
                          case 4:
                            _pushPage(const LettersScreen());
                            break;
                          case 5:
                            _pushPage(const ColorsScreen());
                            break;
                          case 6:
                            _pushPage(const WhWordsScreen());
                            break;
                          case 7:
                            _pushPage(const AppInformationPage());
                            break;
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: horizontalPadding,
            right: horizontalPadding,
            bottom: dockBottomOffset,
            child: _buildEntrance(
              begin: 0.56,
              end: 1.0,
              child: _BottomDock(
                avatar: _buildProfileAvatar(size: compactPhone ? 58 : 62),
                compact: compactPhone,
                onChatTap: () => _pushPage(const ChatbotScreen()),
                onProfileTap: () => _pushPage(const SettingsPage()),
                onSettingsTap: () => _pushPage(const SettingsPage()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GetStartedGuideDialog extends StatelessWidget {
  const _GetStartedGuideDialog({required this.firstName});

  final String firstName;

  @override
  Widget build(BuildContext context) {
    const steps = [
      _GetStartedStep(
        stepNumber: '1',
        icon: Icons.home_rounded,
        title: 'Start from the dashboard',
        description:
            'Use the home screen to open AI Kam, KawAI Reels, and the rest of the learning tools.',
      ),
      _GetStartedStep(
        stepNumber: '2',
        icon: Icons.school_rounded,
        title: 'Practice one lesson at a time',
        description:
            'Try flashcards and topic cards like numbers, colors, letters, days, months, and WH questions.',
      ),
      _GetStartedStep(
        stepNumber: '3',
        icon: Icons.support_agent_rounded,
        title: 'Ask for help anytime',
        description:
            'You may ask our chatbot if you need assistance, want guidance, or are not sure what to open next.',
      ),
    ];

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: PopScope(
        canPop: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            decoration: BoxDecoration(
              color: KawAIColors.cream,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.16),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: KawAIColors.deepTeal.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.rocket_launch_rounded,
                      color: KawAIColors.deepTeal,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Welcome to KawAI, $firstName!',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: KawAIColors.deepTeal,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Here is a quick Get Started guide to help you use the app with confidence.',
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: KawAIColors.ink,
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (final step in steps) ...[
                    _GetStartedStepCard(step: step),
                    const SizedBox(height: 12),
                  ],
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: KawAIColors.softGold.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: KawAIColors.gold.withOpacity(0.28),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          color: KawAIColors.deepTeal,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Tip: You can explore the lessons at your own pace and return to the chatbot whenever you need help.',
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              color: KawAIColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(
                            context,
                          ).pop(_GetStartedAction.openChatbot),
                          icon: const Icon(Icons.chat_bubble_outline_rounded),
                          label: const Text('Ask Chatbot'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: KawAIColors.deepTeal,
                            side: const BorderSide(color: KawAIColors.deepTeal),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.of(
                            context,
                          ).pop(_GetStartedAction.startLearning),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: const Text('Start Learning'),
                          style: FilledButton.styleFrom(
                            backgroundColor: KawAIColors.deepTeal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GetStartedStep {
  const _GetStartedStep({
    required this.stepNumber,
    required this.icon,
    required this.title,
    required this.description,
  });

  final String stepNumber;
  final IconData icon;
  final String title;
  final String description;
}

class _GetStartedStepCard extends StatelessWidget {
  const _GetStartedStepCard({required this.step});

  final _GetStartedStep step;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: KawAIColors.deepTeal.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: KawAIColors.deepTeal,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              step.stepNumber,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(step.icon, color: KawAIColors.gold, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        step.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: KawAIColors.deepTeal,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  step.description,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: KawAIColors.ink,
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

class _HeaderSection extends StatelessWidget {
  const _HeaderSection({
    required this.firstName,
    required this.greeting,
    required this.compact,
  });

  final String firstName;
  final String greeting;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: compact ? 112 : 126,
          decoration: BoxDecoration(
            color: KawAIColors.deepTeal.withOpacity(0.96),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'KawAI',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 26 : 30,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 18 : 20),
                  child: Text(
                    'Dashboard and Learning Hub about deaf culture and sign language',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 13.5 : 15,
                      color: KawAIColors.softGold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: compact ? 10 : 12),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(compact ? 16 : 18),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F3E7).withOpacity(0.96),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 320;

              final content = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Hi, $firstName!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 22 : 26,
                      fontWeight: FontWeight.w800,
                      color: KawAIColors.gold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    greeting,
                    style: TextStyle(
                      fontSize: compact ? 16 : 18,
                      color: Colors.black87,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.waving_hand_rounded,
                      size: 42,
                      color: KawAIColors.gold,
                    ),
                    const SizedBox(height: 10),
                    content,
                  ],
                );
              }

              return Row(
                children: [
                  const Icon(
                    Icons.waving_hand_rounded,
                    size: 46,
                    color: KawAIColors.gold,
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: content),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HomeAnnouncementImage extends StatelessWidget {
  const _HomeAnnouncementImage({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: double.infinity,
        height: 180,
        child: DecoratedBox(
          decoration: BoxDecoration(color: KawAIColors.mist),
          child: Image.network(
            imageUrl,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) {
                return child;
              }

              return const Center(
                child: CircularProgressIndicator(color: KawAIColors.deepTeal),
              );
            },
            errorBuilder: (_, __, ___) =>
                const _HomeAnnouncementImageFallback(),
          ),
        ),
      ),
    );
  }
}

class _HomeAnnouncementImageFallback extends StatelessWidget {
  const _HomeAnnouncementImageFallback();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: KawAIColors.mutedInk,
        size: 34,
      ),
    );
  }
}

class _FeatureGrid extends StatelessWidget {
  const _FeatureGrid({required this.items, required this.onTap});

  final List<_FeatureCardData> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenSize = MediaQuery.sizeOf(context);
        final singleColumn = constraints.maxWidth < 340;
        final compact = screenSize.width < 390 || screenSize.height < 780;
        final spacing = compact ? 12.0 : 14.0;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: singleColumn ? 1 : 2,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: singleColumn
                ? (compact ? 1.3 : 1.4)
                : (compact ? 0.98 : 0.9),
          ),
          itemBuilder: (context, index) {
            return _FeatureBoxCard(
              data: items[index],
              onTap: () => onTap(index),
            );
          },
        );
      },
    );
  }
}

class _LessonSection extends StatelessWidget {
  const _LessonSection({required this.items, required this.onTap});

  final List<_LessonCardData> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenSize = MediaQuery.sizeOf(context);
        final singleColumn = constraints.maxWidth < 360;
        final compact = screenSize.width < 390 || screenSize.height < 780;
        final spacing = compact ? 12.0 : 14.0;

        return Column(
          children: [
            const _SectionTitleBox(title: 'Let\'s Learn to Sign!'),
            SizedBox(height: spacing),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: singleColumn ? 1 : 2,
                crossAxisSpacing: spacing,
                mainAxisSpacing: spacing,
                childAspectRatio: singleColumn
                    ? (compact ? 1.28 : 1.36)
                    : (compact ? 1.02 : 0.9),
              ),
              itemBuilder: (context, index) {
                return _LessonBoxCard(
                  data: items[index],
                  onTap: () => onTap(index),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _SectionTitleBox extends StatelessWidget {
  const _SectionTitleBox({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: KawAIColors.gold,
        ),
      ),
    );
  }
}

class _FeatureBoxCard extends StatelessWidget {
  const _FeatureBoxCard({required this.data, required this.onTap});

  final _FeatureCardData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 190;
        final dense = constraints.maxWidth < 170;
        final padding = dense ? 12.0 : compact ? 14.0 : 16.0;

        return _DashboardBox(
          onTap: onTap,
          padding: EdgeInsets.all(padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: dense ? 17 : compact ? 18 : 20,
                  fontWeight: FontWeight.w800,
                  color: KawAIColors.gold,
                  height: 1.05,
                ),
              ),
              SizedBox(height: dense ? 4 : 6),
              Text(
                data.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: dense ? 11.5 : compact ? 12 : 13,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: dense ? 6 : 8),
              Expanded(
                child: Center(
                  child: SizedBox(
                    height: dense ? 54 : compact ? 62 : 72,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: data.artwork,
                    ),
                  ),
                ),
              ),
              SizedBox(height: dense ? 8 : 10),
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 12 : 14,
                  vertical: dense ? 9 : 11,
                ),
                decoration: BoxDecoration(
                  color: KawAIColors.deepTeal,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        data.buttonLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: KawAIColors.softGold,
                          fontWeight: FontWeight.w800,
                          fontSize: dense ? 12.5 : 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      data.buttonIcon,
                      color: KawAIColors.softGold,
                      size: dense ? 16 : 18,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LessonBoxCard extends StatelessWidget {
  const _LessonBoxCard({required this.data, required this.onTap});

  final _LessonCardData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 190;
        final dense = constraints.maxWidth < 170;
        final padding = dense ? 12.0 : compact ? 14.0 : 16.0;

        return _DashboardBox(
          onTap: onTap,
          padding: EdgeInsets.all(padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: dense ? 38 : compact ? 44 : 50,
                child: FittedBox(fit: BoxFit.scaleDown, child: data.artwork),
              ),
              SizedBox(height: dense ? 6 : 8),
              Text(
                data.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: dense ? 16 : compact ? 17 : 19,
                  fontWeight: FontWeight.w800,
                  color: KawAIColors.gold,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: dense ? 11.5 : compact ? 12 : 13,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DashboardBox extends StatefulWidget {
  const _DashboardBox({
    required this.child,
    required this.padding,
    required this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback onTap;

  @override
  State<_DashboardBox> createState() => _DashboardBoxState();
}

class _DashboardBoxState extends State<_DashboardBox> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      scale: _pressed ? 0.985 : 1,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: Container(
          padding: widget.padding,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.95),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.9)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.12),
                blurRadius: 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _BottomDock extends StatelessWidget {
  const _BottomDock({
    required this.avatar,
    required this.compact,
    required this.onChatTap,
    required this.onProfileTap,
    required this.onSettingsTap,
  });

  final Widget avatar;
  final bool compact;
  final VoidCallback onChatTap;
  final VoidCallback onProfileTap;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final dockHeight = compact ? 94.0 : 106.0;
    final dockTopInset = compact ? 20.0 : 24.0;
    final dockPadding = compact ? 18.0 : 24.0;
    final labelTopPadding = compact ? 24.0 : 28.0;

    return SizedBox(
      height: dockHeight,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: dockTopInset,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                dockPadding,
                compact ? 14 : 16,
                dockPadding,
                compact ? 14 : 16,
              ),
              decoration: BoxDecoration(
                color: KawAIColors.deepTeal.withOpacity(0.97),
                borderRadius: BorderRadius.circular(compact ? 24 : 28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.16),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _DockButton(
                        icon: Icons.chat_bubble_outline_rounded,
                        compact: compact,
                        onTap: onChatTap,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: GestureDetector(
                        onTap: onProfileTap,
                        child: Padding(
                          padding: EdgeInsets.only(top: labelTopPadding),
                          child: Text(
                            'MY PROFILE',
                            style: TextStyle(
                              color: KawAIColors.softGold,
                              fontSize: compact ? 10 : 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _DockButton(
                        icon: Icons.settings_outlined,
                        compact: compact,
                        onTap: onSettingsTap,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            child: GestureDetector(onTap: onProfileTap, child: avatar),
          ),
        ],
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.icon,
    required this.compact,
    required this.onTap,
  });

  final IconData icon;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(
        icon,
        color: KawAIColors.softGold,
        size: compact ? 27 : 30,
      ),
    );
  }
}

class _FeatureCardData {
  const _FeatureCardData({
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.buttonIcon,
    required this.artwork,
  });

  final String title;
  final String subtitle;
  final String buttonLabel;
  final IconData buttonIcon;
  final Widget artwork;
}

class _LessonCardData {
  const _LessonCardData({
    required this.title,
    required this.subtitle,
    required this.artwork,
  });

  final String title;
  final String subtitle;
  final Widget artwork;
}

class _CameraArtwork extends StatelessWidget {
  const _CameraArtwork();

  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.camera_alt_rounded,
      size: 86,
      color: KawAIColors.gold,
    );
  }
}

class _ReelsArtwork extends StatelessWidget {
  const _ReelsArtwork();

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: 118,
        height: 64,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: KawAIColors.deepTeal,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: KawAIColors.softGold,
                size: 26,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 66,
              height: 50,
              decoration: BoxDecoration(
                color: KawAIColors.softGold.withOpacity(0.45),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: KawAIColors.gold.withOpacity(0.5)),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.sign_language_rounded,
                size: 24,
                color: KawAIColors.deepTeal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniCameraArtwork extends StatelessWidget {
  const _MiniCameraArtwork();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Icon(Icons.quiz_rounded, size: 52, color: KawAIColors.gold),
    );
  }
}

class _NumbersArtwork extends StatelessWidget {
  const _NumbersArtwork();

  @override
  Widget build(BuildContext context) {
    return const FittedBox(
      alignment: Alignment.centerLeft,
      fit: BoxFit.scaleDown,
      child: Text(
        '123',
        style: TextStyle(
          fontSize: 52,
          fontWeight: FontWeight.w900,
          color: KawAIColors.gold,
          height: 1,
        ),
      ),
    );
  }
}

class _LettersArtwork extends StatelessWidget {
  const _LettersArtwork();

  @override
  Widget build(BuildContext context) {
    return const FittedBox(
      alignment: Alignment.centerLeft,
      fit: BoxFit.scaleDown,
      child: Text(
        'ABC',
        style: TextStyle(
          fontSize: 48,
          fontWeight: FontWeight.w900,
          color: KawAIColors.deepTeal,
          height: 1,
        ),
      ),
    );
  }
}

class _ColorsArtwork extends StatelessWidget {
  const _ColorsArtwork();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          _ColorSwatch(color: Color(0xFFE25555)),
          SizedBox(width: 6),
          _ColorSwatch(color: Color(0xFFF0B74A)),
          SizedBox(width: 6),
          _ColorSwatch(color: Color(0xFF5BAF6A)),
          SizedBox(width: 6),
          _ColorSwatch(color: Color(0xFF4C86D9)),
        ],
      ),
    );
  }
}

class _WhQuestionsArtwork extends StatelessWidget {
  const _WhQuestionsArtwork();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: KawAIColors.deepTeal.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Text(
          'WH?',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: KawAIColors.deepTeal,
            height: 1,
          ),
        ),
      ),
    );
  }
}

class _MonthsArtwork extends StatelessWidget {
  const _MonthsArtwork();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: KawAIColors.deepTeal.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.calendar_month_rounded,
          size: 30,
          color: KawAIColors.deepTeal,
        ),
      ),
    );
  }
}

class _DaysArtwork extends StatelessWidget {
  const _DaysArtwork();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: KawAIColors.deepTeal.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.view_week_rounded,
          size: 30,
          color: KawAIColors.deepTeal,
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 46,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

class _SystemInfoArtwork extends StatelessWidget {
  const _SystemInfoArtwork();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          color: KawAIColors.deepTeal.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.info_outline_rounded,
          size: 30,
          color: KawAIColors.deepTeal,
        ),
      ),
    );
  }
}
