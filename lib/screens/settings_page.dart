import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kamai/screens/about_developers_page.dart';
import 'package:kamai/screens/edit_account_information_page.dart';
import 'package:kamai/screens/feedback_suggestions_page.dart';
import 'package:kamai/services/auth_session_service.dart';
import 'package:kamai/theme/kawai_theme.dart';

// ============================================================================
// COLOR PALETTE - KawAI Theme
// ============================================================================

class KawAISettingsColors {
  // Primary Brand Colors
  static const Color primaryTeal = KawAIColors.deepTeal;
  static const Color darkTeal = KawAIColors.oceanTeal;

  // Accent Colors
  static const Color gold = KawAIColors.gold;
  static const Color lightGold = KawAIColors.softGold;

  // Status Colors
  static const Color successGreen = KawAIColors.jade;
  static const Color dangerRed = Color(0xFFD32F2F);
  static const Color warningOrange = Color(0xFFFFC107);

  // Green Palette
  static const Color softGreen = KawAIColors.mint;
  static const Color mintGreen = KawAIColors.mist;
  static const Color deepGreen = KawAIColors.jade;

  // Neutral Colors
  static const Color cardWhite = KawAIColors.cream;
  static const Color pureWhite = Colors.white;
  static const Color bgBeige = KawAIColors.cream;
  static const Color bgLightTeal = KawAIColors.mint;
  static const Color bgPageTint = KawAIColors.mist;

  // Text Colors
  static const Color textDark = KawAIColors.ink;
  static const Color textDarkGreen = KawAIColors.ink;
  static const Color textMuted = KawAIColors.mutedInk;
  static const Color textLight = Color(0xFFBDBDBD);
}

// ============================================================================
// SETTINGS PAGE
// ============================================================================

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late Future<_SettingsProfileData> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  /// Load user profile from Firebase Auth and Firestore
  Future<_SettingsProfileData> _loadProfile() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;

      if (currentUser == null) {
        return const _SettingsProfileData(
          displayName: 'Guest User',
          username: '@guest',
          email: 'No active account',
          photoUrl: null,
        );
      }

      // Reload user data from Firebase
      try {
        await currentUser.reload();
      } catch (e) {
        debugPrint('User reload failed: $e');
        // Continue with cached data
      }

      // Get fresh user instance after reload
      final user = FirebaseAuth.instance.currentUser ?? currentUser;

      Map<String, dynamic> data = <String, dynamic>{};

      // Try to load Firestore user document
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        data = snapshot.data() ?? <String, dynamic>{};
      } catch (e) {
        debugPrint('Firestore load failed: $e');
        data = <String, dynamic>{};
      }

      // Extract and format user data
      final authDisplayName = user.displayName?.trim();
      final displayName = _readFirstString(
        data,
        const ['name', 'displayName'],
        fallback: (authDisplayName != null && authDisplayName.isNotEmpty)
            ? authDisplayName
            : 'KamAI User',
      );

      final username = _formatUsername(
        _readFirstString(
          data,
          const ['username'],
          fallback: _extractEmailUsername(user),
        ),
      );

      final email = _readFirstString(
        data,
        const ['email'],
        fallback: user.email?.trim() ?? 'No email available',
      );

      final photoUrl = _readFirstString(
        data,
        const ['profileImageUrl', 'photoURL'],
        fallback: user.photoURL?.trim() ?? '',
      );

      return _SettingsProfileData(
        displayName: displayName,
        username: username,
        email: email,
        photoUrl: photoUrl.isEmpty ? null : photoUrl,
      );
    } catch (e) {
      debugPrint('Profile loading error: $e');
      return const _SettingsProfileData(
        displayName: 'KamAI User',
        username: '@user',
        email: 'Unable to load email',
        photoUrl: null,
      );
    }
  }

  /// Safely read first non-empty string from data map
  String _readFirstString(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '',
  }) {
    try {
      for (final key in keys) {
        if (!data.containsKey(key)) continue;

        final value = data[key];
        if (value is String) {
          final trimmed = value.trim();
          if (trimmed.isNotEmpty) {
            return trimmed;
          }
        }
      }
    } catch (e) {
      debugPrint('Error reading string from data: $e');
    }

    return fallback;
  }

  /// Extract username from email safely
  String _extractEmailUsername(User user) {
    try {
      final email = user.email?.trim();
      if (email == null || email.isEmpty) {
        return 'user';
      }

      final username = email.split('@').first.trim().toLowerCase();
      return username.isEmpty ? 'user' : username;
    } catch (e) {
      debugPrint('Error extracting email username: $e');
      return 'user';
    }
  }

  /// Format username with @ symbol
  String _formatUsername(String value) {
    try {
      final normalized = value.trim();
      if (normalized.isEmpty) {
        return '@user';
      }

      return normalized.startsWith('@') ? normalized : '@$normalized';
    } catch (e) {
      debugPrint('Error formatting username: $e');
      return '@user';
    }
  }

  /// Refresh profile data
  void _refreshProfile() {
    if (mounted) {
      setState(() {
        _profileFuture = _loadProfile();
      });
    }
  }

  /// Open edit account information page
  Future<void> _openEditAccountInformation() async {
    try {
      if (!mounted) return;

      final updated = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const EditAccountInformationPage(),
        ),
      );

      if (!mounted) {
        return;
      }

      if (updated == true) {
        _refreshProfile();
      }
    } catch (e) {
      debugPrint('Error opening edit account page: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error opening account settings')),
        );
      }
    }
  }

  /// Handle logout with confirmation
  Future<void> _handleLogout() async {
    try {
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Log Out',
            style: TextStyle(
              color: KawAISettingsColors.primaryTeal,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'Are you sure you want to log out?',
            style: TextStyle(color: KawAISettingsColors.textMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: KawAISettingsColors.primaryTeal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Log Out'),
            ),
          ],
        ),
      );

      if (confirmed != true) {
        return;
      }

      if (!mounted) return;

      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(
            color: KawAISettingsColors.primaryTeal,
          ),
        ),
      );

      try {
        await AuthSessionService.signOutEverywhere();
      } catch (e) {
        debugPrint('Logout error: $e');
        if (mounted) {
          Navigator.pop(context); // Close loading dialog
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error logging out: ${e.toString()}')),
          );
        }
        return;
      }

      if (mounted) {
        Navigator.pop(context); // Close loading dialog
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      }
    } catch (e) {
      debugPrint('Logout handler error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unexpected error: ${e.toString()}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KawAISettingsColors.bgPageTint,
      body: Stack(
        children: [
          // Background Gradient
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    KawAISettingsColors.bgLightTeal.withOpacity(0.48),
                    KawAISettingsColors.mintGreen,
                    KawAISettingsColors.bgBeige.withOpacity(0.86),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),

          // Background Pattern
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.12,
                child: Image.asset(
                  'assets/bg.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),

          // Decorative Circles
          Positioned(
            top: 118,
            left: -56,
            child: _DecorativeCircle(
              color: KawAISettingsColors.primaryTeal.withOpacity(0.10),
              size: 132,
            ),
          ),
          Positioned(
            top: 228,
            right: -36,
            child: _DecorativeCircle(
              color: KawAISettingsColors.primaryTeal.withOpacity(0.16),
              size: 148,
            ),
          ),

          // Main Content
          SafeArea(
            child: Column(
              children: [
                // Header Bar
                _SettingsHeader(
                  onBackPressed: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                ),

                // Content
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      20,
                      16,
                      MediaQuery.of(context).padding.bottom + 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Profile Card
                        FutureBuilder<_SettingsProfileData>(
                          future: _profileFuture,
                          builder: (context, snapshot) {
                            final fallbackUser =
                                FirebaseAuth.instance.currentUser;

                            final profile = snapshot.data ??
                                _SettingsProfileData(
                                  displayName:
                                      _getDisplayNameSafely(fallbackUser),
                                  username: _formatUsername(
                                    fallbackUser == null
                                        ? 'guest'
                                        : _extractEmailUsername(fallbackUser),
                                  ),
                                  email: _getEmailSafely(fallbackUser),
                                  photoUrl:
                                      fallbackUser?.photoURL?.trim().isEmpty ==
                                              false
                                          ? fallbackUser?.photoURL?.trim()
                                          : null,
                                );

                            return _SettingsProfileCard(
                              profile: profile,
                              isLoading: snapshot.connectionState ==
                                      ConnectionState.waiting &&
                                  !snapshot.hasData,
                            );
                          },
                        ),
                        const SizedBox(height: 20),

                        // Settings Tiles Container
                        Container(
                          decoration: BoxDecoration(
                            color: KawAISettingsColors.cardWhite,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: KawAISettingsColors.primaryTeal
                                    .withOpacity(0.08),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              _SettingsTile(
                                icon: Icons.code_outlined,
                                label: 'About the Developers',
                                color: KawAISettingsColors.primaryTeal,
                                onTap: () {
                                  _navigateTo(
                                    context,
                                    const AboutDevelopersPage(),
                                  );
                                },
                              ),
                              const _SettingsDivider(),
                              _SettingsTile(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Feedback and Suggestions',
                                color: KawAISettingsColors.primaryTeal,
                                onTap: () {
                                  _navigateTo(
                                    context,
                                    const FeedbackSuggestionsPage(),
                                  );
                                },
                              ),
                              const _SettingsDivider(),
                              _SettingsTile(
                                icon: Icons.manage_accounts_outlined,
                                label: 'Edit Account Information',
                                color: KawAISettingsColors.primaryTeal,
                                onTap: () {
                                  _openEditAccountInformation();
                                },
                              ),
                              const _SettingsDivider(),
                              _SettingsTile(
                                icon: Icons.delete_outline_rounded,
                                label: 'Delete My Account',
                                color: KawAISettingsColors.dangerRed,
                                dialogTitle: 'Delete My Account',
                                dialogMessage:
                                    'Account deletion is intentionally not wired yet to avoid accidental data loss.',
                                accentColor: KawAISettingsColors.dangerRed,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Logout Button
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: _handleLogout,
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  KawAISettingsColors.primaryTeal,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              elevation: 2,
                            ),
                            icon: const Icon(Icons.logout_rounded, size: 20),
                            label: const Text(
                              'Log Out',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Helper to get display name safely
  String _getDisplayNameSafely(User? user) {
    try {
      final displayName = user?.displayName?.trim();
      return (displayName != null && displayName.isNotEmpty)
          ? displayName
          : 'KamAI User';
    } catch (e) {
      debugPrint('Error getting display name: $e');
      return 'KamAI User';
    }
  }

  /// Helper to get email safely
  String _getEmailSafely(User? user) {
    try {
      final email = user?.email?.trim();
      return (email != null && email.isNotEmpty)
          ? email
          : 'No email available';
    } catch (e) {
      debugPrint('Error getting email: $e');
      return 'No email available';
    }
  }

  /// Safe navigation helper
  Future<void> _navigateTo(BuildContext context, Widget page) async {
    try {
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => page),
      );
    } catch (e) {
      debugPrint('Navigation error: $e');
      if (mounted) {
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Navigation error occurred')),
        );
      }
    }
  }
}

// ============================================================================
// SETTINGS PROFILE DATA MODEL
// ============================================================================

class _SettingsProfileData {
  const _SettingsProfileData({
    required this.displayName,
    required this.username,
    required this.email,
    required this.photoUrl,
  });

  final String displayName;
  final String username;
  final String email;
  final String? photoUrl;
}

// ============================================================================
// SETTINGS HEADER
// ============================================================================

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({required this.onBackPressed});

  final VoidCallback onBackPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            KawAISettingsColors.primaryTeal,
            KawAISettingsColors.darkTeal,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
        boxShadow: [
          BoxShadow(
            color: KawAISettingsColors.primaryTeal.withOpacity(0.2),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onBackPressed,
            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
            tooltip: 'Go back',
          ),
          const Expanded(
            child: Text(
              'Settings',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

// ============================================================================
// SETTINGS PROFILE CARD
// ============================================================================

class _SettingsProfileCard extends StatelessWidget {
  const _SettingsProfileCard({
    required this.profile,
    required this.isLoading,
  });

  final _SettingsProfileData profile;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: KawAISettingsColors.pureWhite.withOpacity(0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: KawAISettingsColors.softGreen.withOpacity(0.55),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: KawAISettingsColors.primaryTeal.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SettingsProfileAvatar(
            displayName: profile.displayName,
            photoUrl: profile.photoUrl,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Signed in account',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: KawAISettingsColors.textMuted,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: KawAISettingsColors.lightGold.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: KawAISettingsColors.gold
                              .withOpacity(0.3),
                        ),
                      ),
                      child: Text(
                        isLoading ? 'Loading...' : 'Active',
                        style: const TextStyle(
                          color: KawAISettingsColors.primaryTeal,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: KawAISettingsColors.textDarkGreen,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  profile.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: KawAISettingsColors.primaryTeal,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  profile.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: KawAISettingsColors.textMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Your account details are shown here and will update after editing your profile information.',
                  style: TextStyle(
                    fontSize: 11,
                    color: KawAISettingsColors.textMuted.withOpacity(0.8),
                    height: 1.5,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// SETTINGS PROFILE AVATAR
// ============================================================================

class _SettingsProfileAvatar extends StatelessWidget {
  const _SettingsProfileAvatar({
    required this.displayName,
    required this.photoUrl,
  });

  final String displayName;
  final String? photoUrl;

  String get _initials {
    try {
      final cleaned = displayName.trim();
      if (cleaned.isEmpty) {
        return 'KA';
      }

      final parts = cleaned.split(RegExp(r'\s+'));
      if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
        return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
      }

      if (parts.isNotEmpty && parts[0].isNotEmpty) {
        final firstTwo = parts[0].substring(
          0,
          (parts[0].length).clamp(1, 2),
        );
        return firstTwo.toUpperCase();
      }

      return 'KA';
    } catch (e) {
      debugPrint('Error generating initials: $e');
      return 'KA';
    }
  }

  @override
  Widget build(BuildContext context) {
    final normalizedUrl = photoUrl?.trim();
    final hasPhoto = normalizedUrl != null && normalizedUrl.isNotEmpty;

    return Container(
      width: 74,
      height: 74,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: KawAISettingsColors.softGreen.withOpacity(0.7),
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: KawAISettingsColors.primaryTeal.withOpacity(0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child: hasPhoto
            ? Image.network(
                normalizedUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  debugPrint('Image loading error: $error');
                  return _buildFallbackAvatar();
                },
              )
            : _buildFallbackAvatar(),
      ),
    );
  }

  Widget _buildFallbackAvatar() {
    return Container(
      color: KawAISettingsColors.primaryTeal,
      alignment: Alignment.center,
      child: Text(
        _initials,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}

// ============================================================================
// SETTINGS TILE
// ============================================================================

class _SettingsTile extends StatefulWidget {
  const _SettingsTile({
    required this.icon,
    required this.label,
    required this.color,
    this.dialogTitle,
    this.dialogMessage,
    this.onTap,
    this.accentColor,
  });

  final IconData icon;
  final String label;
  final Color color;
  final String? dialogTitle;
  final String? dialogMessage;
  final VoidCallback? onTap;
  final Color? accentColor;

  @override
  State<_SettingsTile> createState() => _SettingsTileState();
}

class _SettingsTileState extends State<_SettingsTile> {

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: _handleTap,
        onHighlightChanged: (value) {
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Icon(
                widget.icon,
                color: widget.color,
                size: 24,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: widget.color,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: widget.color.withOpacity(0.5),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleTap() async {
    try {
      if (widget.onTap != null) {
        widget.onTap!.call();
        return;
      }

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            widget.dialogTitle ?? widget.label,
            style: TextStyle(
              color: widget.accentColor ?? widget.color,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          content: Text(
            widget.dialogMessage ?? '',
            style: const TextStyle(
              color: KawAISettingsColors.textMuted,
              height: 1.6,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (Navigator.canPop(dialogContext)) {
                  Navigator.pop(dialogContext);
                }
              },
              child: const Text(
                'Close',
                style: TextStyle(color: KawAISettingsColors.primaryTeal),
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('Dialog error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }
}

// ============================================================================
// SETTINGS DIVIDER
// ============================================================================

class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 18,
      endIndent: 18,
      color: KawAISettingsColors.gold.withOpacity(0.18),
    );
  }
}

// ============================================================================
// DECORATIVE CIRCLE
// ============================================================================

class _DecorativeCircle extends StatelessWidget {
  const _DecorativeCircle({
    required this.color,
    required this.size,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color,
            blurRadius: size * 0.3,
            spreadRadius: size * 0.05,
          ),
        ],
      ),
    );
  }
}
