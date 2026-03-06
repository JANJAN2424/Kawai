import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _bioController = TextEditingController();
  
  bool _isLoading = false;
  bool _waitingForVerification = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  
  String _selectedGender = 'Male';
  String _selectedMonth = 'Jan';
  int _selectedDay = 1;
  int _selectedYear = 2000;
  String _userType = 'Hard of Hearing';
  // String _selectedRegion = 'NCR';
  String _selectedLanguagePreference = 'Filipino Sign Language (FSL)';
  
  Timer? _verificationTimer;
  Timer? _cleanupTimer;

  // final List<String> _regions = [
  //   'NCR', 'CAR', 'Region I', 'Region II', 'Region III', 'Region IV-A',
  //   'Region IV-B', 'Region V', 'Region VI', 'Region VII', 'Region VIII',
  //   'Region IX', 'Region X', 'Region XI', 'Region XII', 'Region XIII', 'BARMM'
  // ];

  final List<String> _languagePreferences = [
    'Filipino Sign Language (FSL)',
    'American Sign Language (ASL)',
    'Both FSL and ASL'
  ];

  @override
  void dispose() {
    _verificationTimer?.cancel();
    _cleanupTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  bool isValidGmail(String email) {
    final trimmedEmail = email.trim().toLowerCase();
    return trimmedEmail.endsWith('@gmail.com') && trimmedEmail.length > 10;
  }

  bool isValidPhone(String phone) {
    // Philippine phone number validation (09XXXXXXXXX or +639XXXXXXXXX)
    final phoneRegex = RegExp(r'^(09|\+639)\d{9}$');
    return phoneRegex.hasMatch(phone.trim());
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (!isValidGmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please use a valid Gmail address (@gmail.com)"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    
    try {
      UserCredential userCredential = 
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Comprehensive user data for Firestore
      final userData = {
        // Basic Information
        'name': _nameController.text.trim(),
        'email': email,
        'username': _usernameController.text.trim().toLowerCase(),
        'gender': _selectedGender,
        'dateOfBirth': '$_selectedMonth $_selectedDay, $_selectedYear',
        
        // Contact Information
        'phoneNumber': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
        // 'region': _selectedRegion,
        
        // User Preferences
        'userType': _userType,
        'languagePreference': _selectedLanguagePreference,
        'bio': _bioController.text.trim(),
        
        // Account Status
        'verified': false,
        'isActive': true,
        'accountStatus': 'pending_verification',
        
        // Metadata
        'createdAt': FieldValue.serverTimestamp(),
        'lastUpdated': FieldValue.serverTimestamp(),
        'profileComplete': false,
        
        // App Usage Stats (initial values)
        'lessonsCompleted': 0,
        'quizzesCompleted': 0,
        'totalScore': 0,
        'learningStreak': 0,
        'lastLoginDate': null,
        
        // Preferences
        'notificationsEnabled': true,
        'darkModeEnabled': false,
        'soundEnabled': true,
        
        // Profile
        'profileImageUrl': '',
        'level': 'Beginner',
        'badges': [],
        'achievements': [],
      };

      // Store user data in Firestore (pending_users collection)
      await FirebaseFirestore.instance
          .collection('pending_users')
          .doc(userCredential.user!.uid)
          .set(userData);

      // Send email verification through Firebase
      try {
        await userCredential.user?.sendEmailVerification();
        print('✓ Verification email sent successfully to: $email');
      } catch (emailError) {
        print('✗ Error sending verification email: $emailError');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Warning: Could not send verification email: $emailError'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
      
      print('User created with UID: ${userCredential.user?.uid}');
      print('User data stored in Firestore with ${userData.length} fields');

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        // Show dialog immediately
        _showVerificationDialog(email);
        
        // Start verification check and cleanup after dialog is shown
        _startVerificationCheck(userCredential.user);
        _startCleanupTimer(userCredential.user);
      }

    } on FirebaseAuthException catch (e) {
      String errorMessage;
      switch (e.code) {
        case 'email-already-in-use':
          errorMessage = 'This email is already registered';
          break;
        case 'weak-password':
          errorMessage = 'Password is too weak';
          break;
        default:
          errorMessage = e.message ?? "Registration failed";
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted && !_waitingForVerification) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _startVerificationCheck(User? user) {
    _verificationTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      try {
        print('Checking email verification status...');
        await user?.reload();
        final currentUser = FirebaseAuth.instance.currentUser;
        
        print('Email verified: ${currentUser?.emailVerified}');
        
        if (currentUser?.emailVerified == true) {
          print('✓ Email verified! Processing...');
          timer.cancel();
          _cleanupTimer?.cancel();
          
          // Update verified status in pending_users
          await FirebaseFirestore.instance
              .collection('pending_users')
              .doc(currentUser!.uid)
              .update({
                'verified': true,
                'accountStatus': 'active',
                'verifiedAt': FieldValue.serverTimestamp(),
              });

          // Get user data from pending_users
          final userData = await FirebaseFirestore.instance
              .collection('pending_users')
              .doc(currentUser.uid)
              .get();

          // Move to main users collection
          await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .set(userData.data()!);

          // Delete from pending_users
          await FirebaseFirestore.instance
              .collection('pending_users')
              .doc(currentUser.uid)
              .delete();
          
          print('✓ User data moved to main collection');
          
          if (mounted) {
            Navigator.of(context).pop(); // Close dialog
            
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.white),
                    SizedBox(width: 12),
                    Expanded(child: Text("Email verified successfully! Please login.")),
                  ],
                ),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 4),
              ),
            );

            await FirebaseAuth.instance.signOut();
            Navigator.of(context).pop(); // Back to login
          }
        }
      } catch (e) {
        print('✗ Error checking verification: $e');
      }
    });
  }

  void _startCleanupTimer(User? user) {
    _cleanupTimer = Timer(const Duration(minutes: 10), () async {
      try {
        await user?.reload();
        final currentUser = FirebaseAuth.instance.currentUser;
        
        if (currentUser?.emailVerified == false) {
          await FirebaseFirestore.instance
              .collection('pending_users')
              .doc(currentUser!.uid)
              .delete();
          
          await currentUser.delete();
          
          if (mounted) {
            _verificationTimer?.cancel();
            Navigator.of(context).pop();
            
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Verification timeout. Please register again."),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
      } catch (e) {
        print('✗ Error during cleanup: $e');
      }
    });
  }

  void _showVerificationDialog(String email) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF4DD4D4).withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.mark_email_read, color: Color(0xFF4DD4D4), size: 28),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  "Verify Your Email",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF4DD4D4)),
              ),
              const SizedBox(height: 24),
              Text(
                "A verification email has been sent to:",
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                email,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2B8A8A),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.blue, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          "Waiting for verification...",
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue[800],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "Please follow these steps:",
                      style: TextStyle(fontSize: 13, color: Colors.grey[700], fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    _buildStep("1", "Check your Gmail inbox"),
                    _buildStep("2", "Open the verification email"),
                    _buildStep("3", "Click the verification link"),
                    _buildStep("4", "Wait for automatic login"),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "Check spam folder if not in inbox",
                              style: TextStyle(fontSize: 11, color: Colors.grey[700]),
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
          actions: [
            TextButton.icon(
              onPressed: () async {
                try {
                  await FirebaseAuth.instance.currentUser?.sendEmailVerification();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Verification email resent! Check your Gmail."),
                        backgroundColor: Colors.green,
                        duration: Duration(seconds: 3),
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("Error: $e"),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.refresh),
              label: const Text("Resend Email"),
            ),
            TextButton.icon(
              onPressed: () async {
                _verificationTimer?.cancel();
                _cleanupTimer?.cancel();
                
                try {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user != null) {
                    await FirebaseFirestore.instance.collection('pending_users').doc(user.uid).delete();
                    await user.delete();
                  }
                  await FirebaseAuth.instance.signOut();
                } catch (e) {
                  await FirebaseAuth.instance.signOut();
                }
                
                if (context.mounted) {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.close),
              label: const Text("Cancel"),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF4DD4D4),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, color: Colors.grey[800]),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF00782B), 
      appBar: AppBar(
        backgroundColor: const Color(0xFF00782B), 
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Logo
                Center(
                  child: Image.asset(
                    'assets/icon.png',
                    height: 80,
                    width: 80,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 80,
                        width: 80,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(Icons.sign_language, size: 50, color: Colors.white),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                
                Center(
                  child: Column(
                    children: [
                      // const Text(
                      //   'KamAI',
                      //   style: TextStyle(
                      //     fontSize: 32,
                      //     fontWeight: FontWeight.bold,
                      //     color: Colors.white,
                      //     letterSpacing: 1.5,
                      //   ),
                      // ),
                      // const SizedBox(height: 4),
                      Text(
                        'Your AI Filipino Sign Language (FSL)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                
                // Section: Basic Information
                _buildSectionHeader('Basic Information'),
                const SizedBox(height: 16),
                
                _buildWhiteTextField('Full Name', _nameController),
                const SizedBox(height: 16),
                
                _buildWhiteTextField('Username', _usernameController),
                const SizedBox(height: 16),
                
                _buildWhiteTextField('Email', _emailController, keyboardType: TextInputType.emailAddress),
                const SizedBox(height: 16),
                
                _buildDropdownField('Gender', ['Male', 'Female', 'Other'], _selectedGender, (value) {
                  setState(() => _selectedGender = value!);
                }),
                const SizedBox(height: 16),
                
                // Date of Birth
                const Text('Date of Birth', style: TextStyle(color: Colors.white, fontSize: 14)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildDropdownField('', 
                        ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
                        _selectedMonth, (value) => setState(() => _selectedMonth = value!), showLabel: false),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildDropdownField('',
                        List.generate(31, (i) => (i + 1).toString()),
                        _selectedDay.toString(), (value) => setState(() => _selectedDay = int.parse(value!)), showLabel: false),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildDropdownField('',
                        List.generate(100, (i) => (2025 - i).toString()),
                        _selectedYear.toString(), (value) => setState(() => _selectedYear = int.parse(value!)), showLabel: false),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                
                // Section: Contact Information
                _buildSectionHeader('Contact Information'),
                const SizedBox(height: 16),
                
                _buildWhiteTextField('Phone Number', _phoneController, 
                  keyboardType: TextInputType.phone,
                  hint: 'e.g., 09123456789'),
                const SizedBox(height: 16),
                
                _buildWhiteTextField('Address', _addressController, 
                  maxLines: 2,
                  hint: 'Street, Barangay, City'),
                const SizedBox(height: 16),
                
                // _buildDropdownField('Region', _regions, _selectedRegion, (value) {
                //   setState(() => _selectedRegion = value!);
                // }),
                // const SizedBox(height: 24),
                
                // Section: Learning Preferences
                _buildSectionHeader('Learning Preferences'),
                const SizedBox(height: 16),
                
                const Text('User Type', style: TextStyle(color: Colors.white, fontSize: 14)),
                const SizedBox(height: 8),
                Column(
                  children: [
                    _buildRadioTile('Hard of Hearing', 'Hard of Hearing'),
                    _buildRadioTile('Person wanting to learn', 'Person wanting to learn'),
                  ],
                ),
                const SizedBox(height: 16),
                
                _buildDropdownField('Language Preference', _languagePreferences, _selectedLanguagePreference, (value) {
                  setState(() => _selectedLanguagePreference = value!);
                }),
                const SizedBox(height: 16),
                
                _buildWhiteTextField('Bio (Optional)', _bioController, 
                  maxLines: 3,
                  hint: 'Tell us a bit about yourself...',
                  isRequired: false),
                const SizedBox(height: 24),
                
                // Section: Security
                _buildSectionHeader('Security'),
                const SizedBox(height: 16),
                
                _buildWhiteTextField('Password', _passwordController, isPassword: true, obscureText: _obscurePassword, 
                  onTogglePassword: () => setState(() => _obscurePassword = !_obscurePassword)),
                const SizedBox(height: 16),
                
                _buildWhiteTextField('Confirm Password', _confirmPasswordController, isPassword: true, 
                  obscureText: _obscureConfirmPassword, 
                  onTogglePassword: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword)),
                const SizedBox(height: 32),
                
                // Proceed Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleRegister,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF40D06F),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Create Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xFF4DD4D4),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildWhiteTextField(String label, TextEditingController controller, 
      {bool isPassword = false, 
       bool obscureText = false, 
       VoidCallback? onTogglePassword, 
       TextInputType? keyboardType,
       int maxLines = 1,
       String? hint,
       bool isRequired = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 14)),
            if (!isRequired) 
              Text(' (Optional)', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextFormField(
            controller: controller,
            obscureText: isPassword && obscureText,
            keyboardType: keyboardType,
            maxLines: isPassword ? 1 : maxLines,
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              hintText: hint,
              hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
              suffixIcon: isPassword
                  ? IconButton(
                      icon: Icon(obscureText ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                      onPressed: onTogglePassword,
                    )
                  : null,
            ),
            validator: (value) {
              if (!isRequired && (value == null || value.isEmpty)) return null;
              if (value == null || value.isEmpty) return 'This field is required';
              if (label == 'Email' && !isValidGmail(value)) return 'Please use a valid Gmail address';
              if (label == 'Password' && value.length < 6) return 'Password must be at least 6 characters';
              if (label == 'Confirm Password' && value != _passwordController.text) return 'Passwords do not match';
              if (label == 'Phone Number' && !isValidPhone(value)) return 'Invalid phone number (e.g., 09123456789)';
              if (label == 'Username' && value.length < 3) return 'Username must be at least 3 characters';
              return null;
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField(String label, List<String> items, String value, Function(String?) onChanged, {bool showLabel = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showLabel) ...[
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 14)),
          const SizedBox(height: 8),
        ],
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButton<String>(
            value: value,
            isExpanded: true,
            underline: const SizedBox(),
            items: items.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildRadioTile(String title, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _userType == value ? const Color(0xFF4DD4D4) : Colors.transparent,
          width: 2,
        ),
      ),
      child: RadioListTile<String>(
        title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 14)),
        value: value,
        groupValue: _userType,
        activeColor: const Color(0xFF4DD4D4),
        onChanged: (val) => setState(() => _userType = val!),
      ),
    );
  }
}