import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'package:url_launcher/url_launcher.dart';

class FeedbackSuggestionsPage extends StatefulWidget {
  const FeedbackSuggestionsPage({super.key});

  @override
  State<FeedbackSuggestionsPage> createState() =>
      _FeedbackSuggestionsPageState();
}

class _FeedbackSuggestionsPageState extends State<FeedbackSuggestionsPage> {
  static const Color _brandGreen = KawAIColors.deepTeal;
  static const String _recipientEmail = 'thesisgane@gmail.com';

  final TextEditingController _feedbackController = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  String _accountLabel(User? user) {
    final email = user?.email?.trim();
    if (email != null && email.isNotEmpty) {
      return email;
    }

    final displayName = user?.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      return displayName;
    }

    return 'Anonymous user';
  }

  String _encodeQueryParameters(Map<String, String> parameters) {
    return parameters.entries
        .map(
          (entry) =>
              '${Uri.encodeComponent(entry.key)}=${Uri.encodeComponent(entry.value)}',
        )
        .join('&');
  }

  Future<void> _sendFeedback() async {
    final message = _feedbackController.text.trim();
    if (message.isEmpty) {
      _showSnackBar(
        'Please write your feedback first.',
        backgroundColor: Colors.red,
      );
      return;
    }

    setState(() => _isSending = true);

    final user = FirebaseAuth.instance.currentUser;
    final accountLabel = _accountLabel(user);
    final uri = Uri.parse(
      'mailto:$_recipientEmail?${_encodeQueryParameters({
        'subject': 'KamAI Feedback and Suggestions',
        'body': 'User: $accountLabel\n\nFeedback:\n$message',
      })}',
    );

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        _showSnackBar(
          'No email app was available to send your feedback.',
          backgroundColor: Colors.red,
        );
        return;
      }

      if (!mounted) {
        return;
      }

      _showSnackBar('Your email app is ready to send the feedback.');
    } catch (e) {
      _showSnackBar(
        'Unable to open the email app right now.',
        backgroundColor: Colors.red,
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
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

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final accountLabel = _accountLabel(user);

    return Scaffold(
      backgroundColor: KawAIColors.mist,
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(color: KawAIColors.mist),
          ),
          Positioned(
            top: 126,
            right: -24,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: KawAIColors.softGold.withOpacity(0.22),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            top: 300,
            left: -34,
            child: Container(
              width: 98,
              height: 98,
              decoration: BoxDecoration(
                color: KawAIColors.mint.withOpacity(0.75),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.08,
                child: Image.asset(
                  'assets/bg.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Positioned(
            right: 10,
            bottom: 84,
            child: IgnorePointer(
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 124,
                color: _brandGreen.withOpacity(0.10),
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
                          'User Feedback and Suggestions',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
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
                      10,
                      18,
                      10,
                      MediaQuery.of(context).padding.bottom + 22,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        const Text(
                          "We'd like to hear\nyour thoughts...",
                          style: TextStyle(
                            color: KawAIColors.gold,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Our application is continuously being improved to meet the needs of the users. Your feedback would be beneficial for us to better know what improvements should be made in the future.',
                          style: TextStyle(
                            color: KawAIColors.ink.withOpacity(0.72),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Feedback will be sent to $_recipientEmail',
                          style: TextStyle(
                            color: KawAIColors.mutedInk,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Signed in as: $accountLabel',
                          style: TextStyle(
                            color: KawAIColors.deepTeal.withOpacity(0.78),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          decoration: BoxDecoration(
                            color: KawAIColors.cream.withOpacity(0.96),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: KawAIColors.softGold.withOpacity(0.95),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: KawAIColors.deepTeal.withOpacity(0.08),
                                blurRadius: 12,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _feedbackController,
                            maxLines: 7,
                            minLines: 7,
                            textInputAction: TextInputAction.newline,
                            decoration: InputDecoration(
                              hintText: 'Your feedback matters...',
                              hintStyle: TextStyle(
                                color: KawAIColors.mutedInk.withOpacity(0.7),
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                              ),
                              contentPadding: const EdgeInsets.all(16),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 72),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isSending ? null : _sendFeedback,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: KawAIColors.gold,
                              foregroundColor: KawAIColors.deepTeal,
                              minimumSize: const Size.fromHeight(46),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            child: _isSending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: KawAIColors.deepTeal,
                                    ),
                                  )
                                : const Text(
                                    'Send Feedback',
                                    style: TextStyle(
                                      fontSize: 13,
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
