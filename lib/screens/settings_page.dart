import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kamai/screens/about_developers_page.dart';
import 'package:kamai/screens/edit_account_information_page.dart';
import 'package:kamai/screens/feedback_suggestions_page.dart';
import 'package:kamai/services/auth_session_service.dart';

const Color _brandGreen = Color(0xFF00782B);
const Color _dangerRed = Color(0xFFD32F2F);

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

  Future<_SettingsProfileData> _loadProfile() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return const _SettingsProfileData(
        displayName: 'Guest User',
        username: '@guest',
        email: 'No active account',
        photoUrl: null,
      );
    }

    try {
      await currentUser.reload();
    } catch (_) {
      // Keep the cached auth user if reload fails.
    }

    final user = FirebaseAuth.instance.currentUser ?? currentUser;
    Map<String, dynamic> data = <String, dynamic>{};

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      data = snapshot.data() ?? <String, dynamic>{};
    } catch (_) {
      data = <String, dynamic>{};
    }

    final authDisplayName = user.displayName?.trim();
    final displayName = _readFirstString(
      data,
      const ['name', 'displayName'],
      fallback: authDisplayName != null && authDisplayName.isNotEmpty
          ? authDisplayName
          : 'KamAI User',
    );

    final username = _formatUsername(
      _readFirstString(data, const [
        'username',
      ], fallback: _extractEmailUsername(user)),
    );

    final email = _readFirstString(data, const [
      'email',
    ], fallback: user.email?.trim() ?? 'No email available');

    final photoUrl = _readFirstString(data, const [
      'profileImageUrl',
      'photoURL',
    ], fallback: user.photoURL?.trim() ?? '');

    return _SettingsProfileData(
      displayName: displayName,
      username: username,
      email: email,
      photoUrl: photoUrl.isEmpty ? null : photoUrl,
    );
  }

  String _readFirstString(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final key in keys) {
      final value = (data[key] as String?)?.trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }

    return fallback;
  }

  String _extractEmailUsername(User user) {
    final email = user.email?.trim();
    if (email == null || email.isEmpty) {
      return 'user';
    }

    return email.split('@').first.trim().toLowerCase();
  }

  String _formatUsername(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return '@user';
    }

    return normalized.startsWith('@') ? normalized : '@$normalized';
  }

  void _refreshProfile() {
    setState(() {
      _profileFuture = _loadProfile();
    });
  }

  Future<void> _openEditAccountInformation() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const EditAccountInformationPage()),
    );

    if (!mounted) {
      return;
    }

    if (updated == true) {
      _refreshProfile();
    }
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _brandGreen,
              foregroundColor: Colors.white,
            ),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    await AuthSessionService.signOutEverywhere();
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FBF8),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFEAF7EE),
                    Colors.white,
                    const Color(0xFFF4FAF6),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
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
          Positioned(
            top: 118,
            left: -56,
            child: _DecorativeCircle(
              color: _brandGreen.withOpacity(0.10),
              size: 132,
            ),
          ),
          Positioned(
            top: 228,
            right: -36,
            child: _DecorativeCircle(
              color: _brandGreen.withOpacity(0.16),
              size: 148,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Container(
                  height: 76,
                  decoration: const BoxDecoration(
                    color: _brandGreen,
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(32),
                      bottomRight: Radius.circular(32),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                      const Expanded(
                        child: Text(
                          'Settings',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      22,
                      18,
                      MediaQuery.of(context).padding.bottom + 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FutureBuilder<_SettingsProfileData>(
                          future: _profileFuture,
                          builder: (context, snapshot) {
                            final fallbackUser =
                                FirebaseAuth.instance.currentUser;
                            final profile =
                                snapshot.data ??
                                _SettingsProfileData(
                                  displayName:
                                      fallbackUser?.displayName
                                              ?.trim()
                                              .isNotEmpty ==
                                          true
                                      ? fallbackUser!.displayName!.trim()
                                      : 'KamAI User',
                                  username: _formatUsername(
                                    fallbackUser == null
                                        ? 'guest'
                                        : _extractEmailUsername(fallbackUser),
                                  ),
                                  email:
                                      fallbackUser?.email?.trim().isNotEmpty ==
                                          true
                                      ? fallbackUser!.email!.trim()
                                      : 'No email available',
                                  photoUrl: fallbackUser?.photoURL?.trim(),
                                );

                            return _SettingsProfileCard(
                              profile: profile,
                              isLoading:
                                  snapshot.connectionState ==
                                      ConnectionState.waiting &&
                                  !snapshot.hasData,
                            );
                          },
                        ),
                        const SizedBox(height: 18),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.90),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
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
                                color: _brandGreen,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const AboutDevelopersPage(),
                                    ),
                                  );
                                },
                              ),
                              const _SettingsDivider(),
                              _SettingsTile(
                                icon: Icons.chat_bubble_outline_rounded,
                                label: 'Feedback and Suggestions',
                                color: _brandGreen,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const FeedbackSuggestionsPage(),
                                    ),
                                  );
                                },
                              ),
                              const _SettingsDivider(),
                              _SettingsTile(
                                icon: Icons.manage_accounts_outlined,
                                label: 'Edit Account Information',
                                color: _brandGreen,
                                onTap: () {
                                  _openEditAccountInformation();
                                },
                              ),
                              const _SettingsDivider(),
                              const _SettingsTile(
                                icon: Icons.delete_outline_rounded,
                                label: 'Delete My Account',
                                color: _dangerRed,
                                dialogTitle: 'Delete My Account',
                                dialogMessage:
                                    'Account deletion is intentionally not wired yet to avoid accidental data loss.',
                                accentColor: _dangerRed,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _handleLogout,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _brandGreen,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(54),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            icon: const Icon(Icons.logout_rounded),
                            label: const Text(
                              'Log Out',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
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
}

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

class _SettingsProfileCard extends StatelessWidget {
  const _SettingsProfileCard({required this.profile, required this.isLoading});

  final _SettingsProfileData profile;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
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
                          color: Colors.black54,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE7F7EC),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isLoading ? 'Loading' : 'Active',
                        style: const TextStyle(
                          color: _brandGreen,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF163524),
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
                    color: _brandGreen,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  profile.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black54,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Your current account details are shown here and will update after editing your profile information.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.black54,
                    height: 1.4,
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

class _SettingsProfileAvatar extends StatelessWidget {
  const _SettingsProfileAvatar({
    required this.displayName,
    required this.photoUrl,
  });

  final String displayName;
  final String? photoUrl;

  String get _initials {
    final cleaned = displayName.trim();
    if (cleaned.isEmpty) {
      return 'KA';
    }

    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }

    return cleaned.substring(0, cleaned.length.clamp(0, 2)).toUpperCase();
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
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child: hasPhoto
            ? Image.network(
                normalizedUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallbackAvatar(),
              )
            : _fallbackAvatar(),
      ),
    );
  }

  Widget _fallbackAvatar() {
    return Container(
      color: _brandGreen,
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () async {
          if (onTap != null) {
            onTap!.call();
            return;
          }

          await showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                dialogTitle ?? label,
                style: TextStyle(
                  color: accentColor ?? color,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: Text(dialogMessage ?? ''),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Close'),
                ),
              ],
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 18,
      endIndent: 18,
      color: Colors.black.withOpacity(0.08),
    );
  }
}

class _DecorativeCircle extends StatelessWidget {
  const _DecorativeCircle({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}
