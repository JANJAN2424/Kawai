import 'dart:io';

import 'package:flutter/material.dart';
import 'package:kamai/screens/login_page.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'package:path_provider/path_provider.dart';

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  static const String _agreementFileName = 'kamai_user_agreement_v1.txt';

  bool _hasAcceptedAgreement = false;
  bool _isAgreementLoading = true;
  bool _isShowingAgreementDialog = false;

  @override
  void initState() {
    super.initState();
    _loadAgreementState();
  }

  Future<File> _agreementFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_agreementFileName');
  }

  Future<void> _loadAgreementState() async {
    var hasAccepted = false;

    try {
      final file = await _agreementFile();
      if (await file.exists()) {
        hasAccepted = (await file.readAsString()).trim() == 'accepted';
      }
    } catch (_) {
      hasAccepted = false;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _hasAcceptedAgreement = hasAccepted;
      _isAgreementLoading = false;
    });

    if (!hasAccepted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showUserAgreementDialog();
        }
      });
    }
  }

  Future<void> _persistAgreementAcceptance() async {
    final file = await _agreementFile();
    await file.writeAsString('accepted');
  }

  Future<void> _showUserAgreementDialog() async {
    if (_isShowingAgreementDialog) {
      return;
    }

    _isShowingAgreementDialog = true;
    var isChecked = false;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'User Agreement',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: KawAIColors.deepTeal,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Before using KawAI, please confirm that you agree to these terms:',
                ),
                const SizedBox(height: 14),
                const _AgreementPoint(
                  text:
                      'Use the app responsibly and only for respectful, lawful activity.',
                ),
                const _AgreementPoint(
                  text:
                      'Your account details and learning activity may be stored to support app features.',
                ),
                const _AgreementPoint(
                  text:
                      'Do not upload misleading, abusive, or harmful content through the app.',
                ),
                const _AgreementPoint(
                  text:
                      'KawAI supports learning and communication, but it does not replace professional advice.',
                ),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: KawAIColors.mint.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: KawAIColors.deepTeal.withOpacity(0.12),
                    ),
                  ),
                  child: CheckboxListTile(
                    value: isChecked,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: KawAIColors.deepTeal,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    title: const Text(
                      'I have read and agree to the user agreement.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onChanged: (value) {
                      setDialogState(() {
                        isChecked = value ?? false;
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text(
                'Decline',
                style: TextStyle(color: KawAIColors.mutedInk),
              ),
            ),
            ElevatedButton(
              onPressed: isChecked
                  ? () => Navigator.pop(dialogContext, true)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: KawAIColors.deepTeal,
                foregroundColor: Colors.white,
              ),
              child: const Text('Accept'),
            ),
          ],
        ),
      ),
    );
    _isShowingAgreementDialog = false;

    if (accepted == true) {
      await _persistAgreementAcceptance();
      if (!mounted) {
        return;
      }

      setState(() => _hasAcceptedAgreement = true);
      return;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the user agreement before continuing.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _handleProceed() async {
    if (_isAgreementLoading) {
      return;
    }

    if (!_hasAcceptedAgreement) {
      await _showUserAgreementDialog();
      return;
    }

    if (!mounted) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final buttonLabel = _isAgreementLoading
        ? 'Loading...'
        : _hasAcceptedAgreement
        ? 'Proceed'
        : 'Review Agreement';

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: KawAIGradients.appBackground),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white.withOpacity(0.85)),
                    boxShadow: [
                      BoxShadow(
                        color: KawAIColors.deepTeal.withOpacity(0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 124,
                        height: 124,
                        decoration: BoxDecoration(
                          gradient: KawAIGradients.hero,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: [
                            BoxShadow(
                              color: KawAIColors.deepTeal.withOpacity(0.18),
                              blurRadius: 18,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.asset(
                              'assets/icon.png',
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  decoration: BoxDecoration(
                                    color: KawAIColors.deepTeal.withOpacity(0.9),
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
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'KawAI',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: KawAIColors.deepTeal,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your AI Sign Language Translator',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          color: KawAIColors.gold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: KawAIColors.cream.withOpacity(0.92),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: KawAIColors.softGold.withOpacity(0.45),
                          ),
                        ),
                        child: const Text(
                          'Practice sign language with AI tools, learning modules, and accessible app guidance built around the KawAI experience.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.45,
                            color: KawAIColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: KawAIColors.deepTeal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            elevation: 0,
                          ),
                          onPressed: _isAgreementLoading ? null : _handleProceed,
                          child: Text(
                            buttonLabel,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _isAgreementLoading
                            ? null
                            : _showUserAgreementDialog,
                        child: Text(
                          _hasAcceptedAgreement
                              ? 'Review User Agreement'
                              : 'Read User Agreement',
                          style: const TextStyle(
                            color: KawAIColors.deepTeal,
                            fontWeight: FontWeight.w700,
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
      ),
    );
  }
}

class _AgreementPoint extends StatelessWidget {
  const _AgreementPoint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Icon(
              Icons.check_circle_rounded,
              size: 16,
              color: KawAIColors.deepTeal,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
        ],
      ),
    );
  }
}
