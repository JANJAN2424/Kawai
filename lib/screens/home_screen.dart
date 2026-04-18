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

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;

  String _userName = 'Learner';
  String _userInitials = 'L';
  String? _userPhotoUrl;
  bool _isLoadingUser = true;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _loadUserData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_showAnnouncementIfNeeded());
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
    final bottomInset = mediaQuery.padding.bottom;
    final horizontalPadding = width < 360 ? 14.0 : 18.0;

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
                144 + bottomInset,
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
                    ),
                  ),
                  const SizedBox(height: 18),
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
                  const SizedBox(height: 18),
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
            bottom: 12 + (bottomInset * 0.18),
            child: _buildEntrance(
              begin: 0.56,
              end: 1.0,
              child: _BottomDock(
                avatar: _buildProfileAvatar(),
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

class _HeaderSection extends StatelessWidget {
  const _HeaderSection({required this.firstName, required this.greeting});

  final String firstName;
  final String greeting;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 126,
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
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'KawAI',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 2),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Dashboard and Learning Hub about deaf culture and sign language',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, color: KawAIColors.softGold),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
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
        final singleColumn = constraints.maxWidth < 320;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: singleColumn ? 1 : 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: singleColumn ? 1.45 : 0.9,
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
        final singleColumn = constraints.maxWidth < 320;

        return Column(
          children: [
            const _SectionTitleBox(title: 'Let\'s Learn to Sign!'),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: singleColumn ? 1 : 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: singleColumn ? 1.4 : 0.82,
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
    return _DashboardBox(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 180;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 18 : 20,
                  fontWeight: FontWeight.w800,
                  color: KawAIColors.gold,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                data.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 12 : 13,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: Center(child: data.artwork)),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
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
                        style: const TextStyle(
                          color: KawAIColors.softGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      data.buttonIcon,
                      color: KawAIColors.softGold,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LessonBoxCard extends StatelessWidget {
  const _LessonBoxCard({required this.data, required this.onTap});

  final _LessonCardData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _DashboardBox(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 180;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: compact ? 44 : 50, child: data.artwork),
              const SizedBox(height: 8),
              Text(
                data.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 17 : 19,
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
                  fontSize: compact ? 12 : 13,
                  color: Colors.black87,
                ),
              ),
            ],
          );
        },
      ),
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
    required this.onChatTap,
    required this.onProfileTap,
    required this.onSettingsTap,
  });

  final Widget avatar;
  final VoidCallback onChatTap;
  final VoidCallback onProfileTap;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 106,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: 24,
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              decoration: BoxDecoration(
                color: KawAIColors.deepTeal.withOpacity(0.97),
                borderRadius: BorderRadius.circular(28),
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
                        onTap: onChatTap,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: GestureDetector(
                        onTap: onProfileTap,
                        child: const Padding(
                          padding: EdgeInsets.only(top: 28),
                          child: Text(
                            'MY PROFILE',
                            style: TextStyle(
                              color: KawAIColors.softGold,
                              fontSize: 11,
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
  const _DockButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(icon, color: KawAIColors.softGold, size: 30),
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
