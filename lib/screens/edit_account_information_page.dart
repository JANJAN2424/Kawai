import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kamai/theme/kawai_theme.dart';

class EditAccountInformationPage extends StatefulWidget {
  const EditAccountInformationPage({super.key});

  @override
  State<EditAccountInformationPage> createState() =>
      _EditAccountInformationPageState();
}

class _EditAccountInformationPageState
    extends State<EditAccountInformationPage> {
  static const Color _brandGreen = KawAIColors.deepTeal;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  String _currentUsername = '';
  String? _currentProfileImageUrl;

  @override
  void initState() {
    super.initState();
    _loadCurrentDetails();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  String _extractEmailUsername(User? user) {
    final email = user?.email?.trim();
    if (email == null || email.isEmpty) {
      return 'user';
    }
    return email.split('@').first.trim().toLowerCase();
  }

  String _normalizeUsername(String value) {
    final normalized = value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'[^a-z0-9._]'), '');
    return normalized;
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

  String _getInitials(String value) {
    final cleaned = value.trim();
    if (cleaned.isEmpty) {
      return 'KA';
    }

    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }

    return cleaned.substring(0, cleaned.length.clamp(0, 2)).toUpperCase();
  }

  Future<void> _loadCurrentDetails() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = snapshot.data() ?? <String, dynamic>{};
      final authDisplayName = user.displayName?.trim();

      final displayName = _readFirstString(
        data,
        ['name', 'displayName'],
        fallback: authDisplayName != null && authDisplayName.isNotEmpty
            ? authDisplayName
            : 'KamAI User',
      );
      final username = _readFirstString(
        data,
        ['username'],
        fallback: _extractEmailUsername(user),
      );
      final profileImageUrl = _readFirstString(
        data,
        ['profileImageUrl', 'photoURL'],
        fallback: user.photoURL?.trim() ?? '',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _nameController.text = displayName;
        _usernameController.text =
            username.startsWith('@') ? username.substring(1) : username;
        _currentUsername = _normalizeUsername(_usernameController.text);
        _currentProfileImageUrl =
            profileImageUrl.isNotEmpty ? profileImageUrl : null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _isLoading = false);
      _showSnackBar(
        'Unable to load account information right now.',
        backgroundColor: Colors.red,
      );
    }
  }

  Future<void> _saveChanges() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar(
        'You must be logged in to edit your account.',
        backgroundColor: Colors.red,
      );
      return;
    }

    final trimmedName = _nameController.text.trim();
    final normalizedUsername = _normalizeUsername(_usernameController.text);

    if (trimmedName.isEmpty) {
      _showSnackBar('Name is required.', backgroundColor: Colors.red);
      return;
    }
    if (normalizedUsername.length < 3) {
      _showSnackBar(
        'Username must be at least 3 characters.',
        backgroundColor: Colors.red,
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      if (normalizedUsername != _currentUsername) {
        final usernameSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .where('username', isEqualTo: normalizedUsername)
            .limit(1)
            .get();

        final usernameTaken = usernameSnapshot.docs.any(
          (doc) => doc.id != user.uid,
        );
        if (usernameTaken) {
          _showSnackBar(
            'That username is already taken.',
            backgroundColor: Colors.red,
          );
          return;
        }
      }

      await user.updateDisplayName(trimmedName);

      final updateData = <String, dynamic>{
        'name': trimmedName,
        'displayName': trimmedName,
        'username': normalizedUsername,
        'lastUpdated': FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set(updateData, SetOptions(merge: true));

      await user.reload();

      if (!mounted) {
        return;
      }

      _showSnackBar('Account information updated successfully.');
      Navigator.pop(context, true);
    } catch (e) {
      _showSnackBar(
        'Unable to save your account changes right now.',
        backgroundColor: Colors.red,
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showSnackBar(
    String message, {
    Color backgroundColor = _brandGreen,
  }) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
      ),
    );
  }

  Widget _buildProfilePreview() {
    final imageUrl = _currentProfileImageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          imageUrl,
          width: 104,
          height: 104,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildInitialsAvatar(),
        ),
      );
    }

    return _buildInitialsAvatar();
  }

  Widget _buildInitialsAvatar() {
    return Container(
      width: 104,
      height: 104,
      decoration: const BoxDecoration(
        color: _brandGreen,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          _getInitials(_nameController.text),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    String? helperText,
    Widget? prefix,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: KawAIColors.ink,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: KawAIColors.cream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: KawAIColors.softGold.withOpacity(0.55)),
          ),
          child: TextField(
            controller: controller,
            style: const TextStyle(color: KawAIColors.ink),
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              prefixIcon: prefix,
            ),
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 6),
          Text(
            helperText,
            style: TextStyle(
              color: KawAIColors.mutedInk,
              fontSize: 11,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KawAIColors.mist,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    KawAIColors.mint.withOpacity(0.48),
                    KawAIColors.mist,
                    KawAIColors.cream.withOpacity(0.86),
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
            top: 116,
            left: -54,
            child: Container(
              width: 126,
              height: 126,
              decoration: BoxDecoration(
                color: KawAIColors.softGold.withOpacity(0.18),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            top: 250,
            right: -38,
            child: Container(
              width: 144,
              height: 144,
              decoration: BoxDecoration(
                color: KawAIColors.mint.withOpacity(0.72),
                shape: BoxShape.circle,
              ),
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
                          'Edit Account Information',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: KawAIColors.gold,
                          ),
                        )
                      : SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            18,
                            22,
                            18,
                            MediaQuery.of(context).padding.bottom + 22,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: KawAIColors.cream.withOpacity(0.96),
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: KawAIColors.deepTeal
                                          .withOpacity(0.08),
                                      blurRadius: 16,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    // Profile avatar — display only, no tap/edit
                                    _buildProfilePreview(),
                                    const SizedBox(height: 18),
                                    _buildField(
                                      label: 'Name',
                                      controller: _nameController,
                                      helperText:
                                          'This is the basic name shown in your account and reels profile.',
                                    ),
                                    const SizedBox(height: 16),
                                    _buildField(
                                      label: 'Username',
                                      controller: _usernameController,
                                      prefix: const Padding(
                                        padding: EdgeInsets.only(
                                            left: 14, right: 4),
                                        child: Icon(
                                          Icons.alternate_email_rounded,
                                          color: KawAIColors.gold,
                                        ),
                                      ),
                                      helperText:
                                          'Updating your username here also updates the reels username pulled from your user profile.',
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: KawAIColors.cream.withOpacity(0.94),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: KawAIColors.softGold
                                        .withOpacity(0.65),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.lock_outline_rounded,
                                      color: KawAIColors.gold,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Only basic account details are editable here. Password changes are intentionally not included for security.',
                                        style: TextStyle(
                                          color: KawAIColors.ink
                                              .withOpacity(0.78),
                                          fontSize: 12,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton(
                                onPressed: _isSaving ? null : _saveChanges,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: KawAIColors.gold,
                                  foregroundColor: KawAIColors.deepTeal,
                                  minimumSize: const Size.fromHeight(54),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: KawAIColors.deepTeal,
                                        ),
                                      )
                                    : const Text(
                                        'Save Changes',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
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
