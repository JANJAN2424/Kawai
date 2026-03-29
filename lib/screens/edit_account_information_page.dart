import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kamai/services/firebase_service.dart';

class EditAccountInformationPage extends StatefulWidget {
  const EditAccountInformationPage({super.key});

  @override
  State<EditAccountInformationPage> createState() =>
      _EditAccountInformationPageState();
}

class _EditAccountInformationPageState extends State<EditAccountInformationPage> {
  static const Color _brandGreen = Color(0xFF00782B);

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  bool _isLoading = true;
  bool _isSaving = false;
  String _currentUsername = '';
  String? _currentProfileImageUrl;
  String? _selectedImagePath;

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

  Future<void> _pickProfileImage() async {
    try {
      final pickedImage = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1400,
      );

      if (pickedImage == null || !mounted) {
        return;
      }

      setState(() => _selectedImagePath = pickedImage.path);
    } catch (e) {
      _showSnackBar(
        'Unable to open your gallery right now.',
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

      String? nextProfileImageUrl = _currentProfileImageUrl;
      if (_selectedImagePath != null) {
        final uploadedUrl = await FirebaseService().uploadProfileImage(
          _selectedImagePath!,
          'profile_${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        if (uploadedUrl == null || uploadedUrl.isEmpty) {
          _showSnackBar(
            'Unable to upload your new profile image.',
            backgroundColor: Colors.red,
          );
          return;
        }
        nextProfileImageUrl = uploadedUrl;
      }

      await user.updateDisplayName(trimmedName);
      if (nextProfileImageUrl != null && nextProfileImageUrl.isNotEmpty) {
        await user.updatePhotoURL(nextProfileImageUrl);
      }

      final updateData = <String, dynamic>{
        'name': trimmedName,
        'displayName': trimmedName,
        'username': normalizedUsername,
        'lastUpdated': FieldValue.serverTimestamp(),
      };
      if (nextProfileImageUrl != null && nextProfileImageUrl.isNotEmpty) {
        updateData['profileImageUrl'] = nextProfileImageUrl;
        updateData['photoURL'] = nextProfileImageUrl;
      }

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
    final selectedImagePath = _selectedImagePath;
    if (selectedImagePath != null && selectedImagePath.isNotEmpty) {
      return ClipOval(
        child: Image.file(
          File(selectedImagePath),
          width: 104,
          height: 104,
          fit: BoxFit.cover,
        ),
      );
    }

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
            color: Color(0xFF1E1E1E),
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _brandGreen.withOpacity(0.16)),
          ),
          child: TextField(
            controller: controller,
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
              color: Colors.black.withOpacity(0.52),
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
            top: 116,
            left: -54,
            child: Container(
              width: 126,
              height: 126,
              decoration: BoxDecoration(
                color: _brandGreen.withOpacity(0.10),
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
                color: _brandGreen.withOpacity(0.15),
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
                            color: _brandGreen,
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
                                child: Column(
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        _buildProfilePreview(),
                                        Positioned(
                                          right: -2,
                                          bottom: -2,
                                          child: GestureDetector(
                                            onTap: _pickProfileImage,
                                            child: Container(
                                              width: 34,
                                              height: 34,
                                              decoration: const BoxDecoration(
                                                color: _brandGreen,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.camera_alt_rounded,
                                                color: Colors.white,
                                                size: 18,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    OutlinedButton.icon(
                                      onPressed: _pickProfileImage,
                                      icon: const Icon(Icons.photo_library_outlined),
                                      label: const Text('Change Profile Photo'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: _brandGreen,
                                        side: BorderSide(
                                          color: _brandGreen.withOpacity(0.40),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(18),
                                        ),
                                      ),
                                    ),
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
                                        padding: EdgeInsets.only(left: 14, right: 4),
                                        child: Icon(
                                          Icons.alternate_email_rounded,
                                          color: _brandGreen,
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
                                  color: Colors.white.withOpacity(0.92),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.orange.withOpacity(0.20),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.lock_outline_rounded,
                                      color: Colors.orange,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Only basic account details are editable here. Password changes are intentionally not included for security.',
                                        style: TextStyle(
                                          color: Colors.black.withOpacity(0.68),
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
                                  backgroundColor: _brandGreen,
                                  foregroundColor: Colors.white,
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
                                          color: Colors.white,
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
