import 'package:flutter/material.dart';
import 'package:kamai/data/app_knowledge_base.dart';
import 'package:kamai/models/chat_message.dart';
import 'package:kamai/models/chat_session_summary.dart';
import 'package:kamai/services/firebase_service.dart';
import 'package:kamai/services/gemini_chat_service.dart';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  static const Color _brandGreen = Color(0xFF00782B);

  final GeminiChatService _chatService = GeminiChatService();
  final FirebaseService _firebaseService = FirebaseService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();

  List<ChatMessage> _messages = [];
  List<ChatSessionSummary> _chatSessions = [];

  String? _activeSessionId;
  String _activeSessionTitle = 'New Chat';
  bool _isCheckingConfiguration = true;
  bool _isConfigured = false;
  bool _isBootstrappingHistory = true;
  bool _isLoadingConversation = false;
  bool _isSending = false;

  bool get _showStarterPrompts =>
      !_isBusy &&
      !_messages.any((message) => message.author == ChatMessageAuthor.user);

  bool get _showConfigurationNotice =>
      !_isCheckingConfiguration && !_isConfigured;

  bool get _showLoadingNotice =>
      _isBootstrappingHistory || _isLoadingConversation;

  bool get _isBusy =>
      _isSending || _isBootstrappingHistory || _isLoadingConversation;

  @override
  void initState() {
    super.initState();
    _messages = _buildWelcomeMessages();
    _initializeChatbot();
  }

  @override
  void dispose() {
    _chatService.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  List<ChatMessage> _buildWelcomeMessages() {
    return [
      ChatMessage.assistant(
        'Hi, I\'m the KawAI assistant. Ask me about app features, workflows, the Deaf community, accessibility, lessons, reels, or the developer team.',
        includeInHistory: false,
      ),
    ];
  }

  Future<void> _initializeChatbot() async {
    await _loadConfigurationState();
    await _bootstrapChatHistory();
  }

  Future<void> _loadConfigurationState() async {
    final isConfigured = await _chatService.hasUsableConfiguration();
    if (!mounted) {
      return;
    }

    setState(() {
      _isConfigured = isConfigured;
      _isCheckingConfiguration = false;
    });
  }

  Future<void> _bootstrapChatHistory() async {
    final sessions = await _fetchSessions();
    if (!mounted) {
      return;
    }

    setState(() {
      _chatSessions = sessions;
    });

    if (sessions.isEmpty) {
      setState(() => _isBootstrappingHistory = false);
      return;
    }

    await _loadSession(sessions.first, refreshSessions: false);
  }

  Future<List<ChatSessionSummary>> _fetchSessions() async {
    final rawSessions = await _firebaseService.getAllChatSessions();
    return rawSessions.map(ChatSessionSummary.fromMap).toList();
  }

  Future<void> _refreshChatSessions({String? selectedChatId}) async {
    final sessions = await _fetchSessions();
    if (!mounted) {
      return;
    }

    ChatSessionSummary? activeSession;
    final targetId = selectedChatId ?? _activeSessionId;
    if (targetId != null) {
      for (final session in sessions) {
        if (session.id == targetId) {
          activeSession = session;
          break;
        }
      }
    }

    setState(() {
      _chatSessions = sessions;
      if (activeSession != null) {
        _activeSessionTitle = activeSession.displayTitle;
      }
    });
  }

  ChatMessage _mapStoredMessage(Map<String, dynamic> rawMessage) {
    final isUser = rawMessage['isUser'] as bool? ?? false;
    return ChatMessage(
      id:
          (rawMessage['id'] as String? ??
                  DateTime.now().microsecondsSinceEpoch.toString())
              .trim(),
      author: isUser ? ChatMessageAuthor.user : ChatMessageAuthor.assistant,
      text: (rawMessage['text'] as String? ?? '').trim(),
      timestamp: rawMessage['timestamp'] as DateTime? ?? DateTime.now(),
    );
  }

  Future<void> _loadSession(
    ChatSessionSummary session, {
    bool refreshSessions = true,
  }) async {
    setState(() {
      _isLoadingConversation = true;
      _activeSessionId = session.id;
      _activeSessionTitle = session.displayTitle;
    });

    final storedMessages = await _firebaseService.loadChatMessages(session.id);
    final mappedMessages = storedMessages.map(_mapStoredMessage).toList();

    if (!mounted) {
      return;
    }

    setState(() {
      _messages = mappedMessages.isEmpty
          ? _buildWelcomeMessages()
          : mappedMessages;
      _isLoadingConversation = false;
      _isBootstrappingHistory = false;
    });
    _scrollToBottom();

    if (refreshSessions) {
      await _refreshChatSessions(selectedChatId: session.id);
    }
  }

  Future<void> _startNewChat() async {
    _firebaseService.startNewChat();
    _messageController.clear();

    setState(() {
      _activeSessionId = null;
      _activeSessionTitle = 'New Chat';
      _messages = _buildWelcomeMessages();
    });
    _scrollToBottom();
  }

  Future<String?> _ensureActiveSession(String firstMessage) async {
    if (_activeSessionId != null) {
      return _activeSessionId;
    }

    final sessionId = await _firebaseService.createChatSession();
    if (sessionId == null) {
      return null;
    }

    if (!mounted) {
      return sessionId;
    }

    setState(() {
      _activeSessionId = sessionId;
      _activeSessionTitle = _deriveChatTitle(firstMessage);
    });

    await _refreshChatSessions(selectedChatId: sessionId);
    return sessionId;
  }

  String _deriveChatTitle(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return 'New Chat';
    }
    if (trimmed.length <= 40) {
      return trimmed;
    }
    return '${trimmed.substring(0, 40).trim()}...';
  }

  Future<void> _sendMessage([String? presetMessage]) async {
    final text = (presetMessage ?? _messageController.text).trim();
    if (text.isEmpty || _isBusy) {
      return;
    }

    final isFirstUserMessage = !_messages.any(
      (message) => message.author == ChatMessageAuthor.user,
    );
    final userMessage = ChatMessage.user(text);
    _messageController.clear();
    _inputFocusNode.unfocus();

    setState(() {
      _messages.add(userMessage);
      _isSending = true;
    });
    _scrollToBottom();

    String? sessionId;
    try {
      sessionId = await _ensureActiveSession(text);
      if (sessionId != null) {
        await _firebaseService.saveChatMessage(
          text: text,
          isUser: true,
          timestamp: userMessage.timestamp,
          isFirstUserMessage: isFirstUserMessage,
        );
        await _refreshChatSessions(selectedChatId: sessionId);
      }

      final reply = await _chatService.generateReply(history: _messages);
      if (!mounted) {
        return;
      }

      final assistantMessage = ChatMessage.assistant(reply);
      setState(() {
        _messages.add(assistantMessage);
      });

      if (sessionId != null) {
        await _firebaseService.saveChatMessage(
          text: reply,
          isUser: false,
          timestamp: assistantMessage.timestamp,
        );
        await _refreshChatSessions(selectedChatId: sessionId);
      }
    } on GeminiChatException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _messages.add(
          ChatMessage.assistant(
            error.message,
            includeInHistory: false,
            isError: true,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _openHistorySheet() async {
    if (_isLoadingConversation || _isBootstrappingHistory) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return FractionallySizedBox(
          heightFactor: 0.78,
          child: _ChatHistorySheet(
            sessions: _chatSessions,
            activeSessionId: _activeSessionId,
            onNewChat: () {
              Navigator.pop(sheetContext);
              _startNewChat();
            },
            onSelectSession: (session) {
              Navigator.pop(sheetContext);
              _loadSession(session);
            },
            onRenameSession: (session) {
              Navigator.pop(sheetContext);
              _promptRenameSession(session);
            },
            onDeleteSession: (session) {
              Navigator.pop(sheetContext);
              _confirmDeleteSession(session);
            },
          ),
        );
      },
    );
  }

  Future<void> _promptRenameSession(ChatSessionSummary session) async {
    final controller = TextEditingController(text: session.displayTitle);
    final renamedTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Rename Chat'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(hintText: 'Enter a chat title'),
            onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: _brandGreen,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();

    final normalizedTitle = renamedTitle?.trim() ?? '';
    if (normalizedTitle.isEmpty) {
      return;
    }

    await _firebaseService.renameChatSession(session.id, normalizedTitle);
    if (!mounted) {
      return;
    }

    if (_activeSessionId == session.id) {
      setState(() => _activeSessionTitle = normalizedTitle);
    }

    await _refreshChatSessions(selectedChatId: session.id);
  }

  Future<void> _confirmDeleteSession(ChatSessionSummary session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Delete Chat'),
          content: Text(
            'Delete "${session.displayTitle}" and all of its messages?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    await _firebaseService.deleteChatSession(session.id);
    if (!mounted) {
      return;
    }

    if (_activeSessionId == session.id) {
      await _startNewChat();
    }

    await _refreshChatSessions();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  int get _listItemCount {
    return 1 +
        (_showConfigurationNotice ? 1 : 0) +
        (_showLoadingNotice ? 1 : 0) +
        (_showStarterPrompts ? 1 : 0) +
        _messages.length +
        (_isSending ? 1 : 0);
  }

  Widget _buildListItem(BuildContext context, int index) {
    var cursor = 0;

    if (index == cursor++) {
      return _ChatHeroCard(
        activeTitle: _activeSessionTitle,
        savedChatCount: _chatSessions.length,
      );
    }

    if (_showConfigurationNotice) {
      if (index == cursor++) {
        return const _ConfigurationNotice();
      }
    }

    if (_showLoadingNotice) {
      if (index == cursor++) {
        return _LoadingConversationCard(
          label: _isBootstrappingHistory
              ? 'Loading saved chats...'
              : 'Opening conversation...',
        );
      }
    }

    if (_showStarterPrompts) {
      if (index == cursor++) {
        return _StarterPromptSection(
          prompts: AppKnowledgeBase.starterPrompts,
          onPromptSelected: _sendMessage,
          isBusy: _isBusy,
        );
      }
    }

    final messageStart = cursor;
    final messageEnd = messageStart + _messages.length;
    if (index >= messageStart && index < messageEnd) {
      return _ChatBubble(message: _messages[index - messageStart]);
    }

    if (_isSending && index == messageEnd) {
      return const _TypingIndicatorBubble();
    }

    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3FAF5),
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFEAF7EE),
                    Colors.white,
                    const Color(0xFFF5FBF7),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Positioned(
            top: 110,
            right: -36,
            child: Container(
              width: 148,
              height: 148,
              decoration: BoxDecoration(
                color: _brandGreen.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            top: 290,
            left: -52,
            child: Container(
              width: 134,
              height: 134,
              decoration: BoxDecoration(
                color: _brandGreen.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Container(
                  height: 88,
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
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'KawAI Assistant',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              _activeSessionId == null
                                  ? 'New chat ready'
                                  : _activeSessionTitle,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _openHistorySheet,
                        tooltip: 'Chat history',
                        icon: const Icon(
                          Icons.history_rounded,
                          color: Colors.white,
                        ),
                      ),
                      IconButton(
                        onPressed: _isBusy ? null : _startNewChat,
                        tooltip: 'New chat',
                        icon: const Icon(
                          Icons.add_comment_outlined,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      MediaQuery.of(context).padding.bottom + 12,
                    ),
                    itemCount: _listItemCount,
                    itemBuilder: _buildListItem,
                  ),
                ),
                _ChatComposer(
                  controller: _messageController,
                  focusNode: _inputFocusNode,
                  isSending: _isBusy,
                  onSend: () => _sendMessage(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatHeroCard extends StatelessWidget {
  const _ChatHeroCard({
    required this.activeTitle,
    required this.savedChatCount,
  });

  final String activeTitle;
  final int savedChatCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF00782B).withOpacity(0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.smart_toy_outlined,
              color: Color(0xFF00782B),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ask about KawAI',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF103321),
                  ),
                ),
                Text(
                  'Current chat: $activeTitle\nSaved chats: $savedChatCount',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: Colors.black54,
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

class _LoadingConversationCard extends StatelessWidget {
  const _LoadingConversationCard({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCEBDF)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFF00782B),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF0E5E28),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfigurationNotice extends StatelessWidget {
  const _ConfigurationNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0C36D)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.key_outlined, color: Color(0xFF9A6C00)),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Live Gemini replies need an API key. Add it to assets/config/gemini_config.json or launch with --dart-define=GEMINI_API_KEY=your_key.',
              style: TextStyle(
                color: Color(0xFF6E4F00),
                fontSize: 12,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StarterPromptSection extends StatelessWidget {
  const _StarterPromptSection({
    required this.prompts,
    required this.onPromptSelected,
    required this.isBusy,
  });

  final List<String> prompts;
  final ValueChanged<String> onPromptSelected;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Try one of these',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF103321),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final prompt in prompts)
                ActionChip(
                  onPressed: isBusy ? null : () => onPromptSelected(prompt),
                  label: Text(prompt),
                  backgroundColor: const Color(0xFFEAF7EE),
                  side: BorderSide.none,
                  labelStyle: const TextStyle(
                    color: Color(0xFF0E5E28),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isFromUser;
    final background = isUser
        ? const LinearGradient(
            colors: [Color(0xFF00782B), Color(0xFF0BA43B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          )
        : LinearGradient(
            colors: message.isError
                ? [const Color(0xFFFFF0F0), const Color(0xFFFFFBFB)]
                : [Colors.white, const Color(0xFFF5FBF7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );

    final labelColor = isUser
        ? Colors.white70
        : message.isError
        ? const Color(0xFFB43C3C)
        : const Color(0xFF0E5E28);

    final textColor = isUser
        ? Colors.white
        : message.isError
        ? const Color(0xFF6C2D2D)
        : const Color(0xFF173126);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            gradient: background,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isUser ? 18 : 6),
              bottomRight: Radius.circular(isUser ? 6 : 18),
            ),
            border: isUser
                ? null
                : Border.all(
                    color: message.isError
                        ? const Color(0xFFF3C4C4)
                        : const Color(0xFFE1EFE5),
                  ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isUser
                    ? 'You'
                    : message.isError
                    ? 'System'
                    : 'KawAI AI',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: labelColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message.text,
                style: TextStyle(fontSize: 14, height: 1.45, color: textColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypingIndicatorBubble extends StatelessWidget {
  const _TypingIndicatorBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(6),
            bottomRight: Radius.circular(18),
          ),
          border: Border.all(color: const Color(0xFFE1EFE5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: const _TypingDots(),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase = (_controller.value + index * 0.18) % 1.0;
            final opacity = 0.30 + (1.0 - (phase - 0.5).abs() * 2) * 0.70;

            return Container(
              width: 8,
              height: 8,
              margin: EdgeInsets.only(right: index == 2 ? 0 : 6),
              decoration: BoxDecoration(
                color: const Color(
                  0xFF00782B,
                ).withOpacity(opacity.clamp(0.0, 1.0)),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}

class _ChatComposer extends StatelessWidget {
  const _ChatComposer({
    required this.controller,
    required this.focusNode,
    required this.isSending,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isSending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF4FAF6),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFD5E8DA)),
              ),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: const InputDecoration(
                  hintText:
                      'Ask about features, workflows, the Deaf community, or the team...',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 52,
            height: 52,
            child: ElevatedButton(
              onPressed: isSending ? null : onSend,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00782B),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                padding: EdgeInsets.zero,
                elevation: 0,
              ),
              child: isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatHistorySheet extends StatelessWidget {
  const _ChatHistorySheet({
    required this.sessions,
    required this.activeSessionId,
    required this.onNewChat,
    required this.onSelectSession,
    required this.onRenameSession,
    required this.onDeleteSession,
  });

  final List<ChatSessionSummary> sessions;
  final String? activeSessionId;
  final VoidCallback onNewChat;
  final ValueChanged<ChatSessionSummary> onSelectSession;
  final ValueChanged<ChatSessionSummary> onRenameSession;
  final ValueChanged<ChatSessionSummary> onDeleteSession;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF8FCF9),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 12),
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Chat History',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF103321),
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: onNewChat,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00782B),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_comment_outlined, size: 18),
                  label: const Text('New Chat'),
                ),
              ],
            ),
          ),
          Expanded(
            child: sessions.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 28),
                      child: Text(
                        'No saved chat history yet. Start a new conversation and it will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    itemCount: sessions.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final session = sessions[index];
                      final isActive = session.id == activeSessionId;
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => onSelectSession(session),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? const Color(0xFFE7F7EC)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isActive
                                    ? const Color(0xFF00782B)
                                    : const Color(0xFFE2EEE5),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        session.displayTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF103321),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${session.messageCount} messages - ${_formatTimestamp(session.lastMessageAt)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'rename') {
                                      onRenameSession(session);
                                      return;
                                    }
                                    if (value == 'delete') {
                                      onDeleteSession(session);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem<String>(
                                      value: 'rename',
                                      child: Text('Rename'),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'delete',
                                      child: Text('Delete'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  static String _formatTimestamp(DateTime dateTime) {
    final now = DateTime.now();
    final isToday =
        now.year == dateTime.year &&
        now.month == dateTime.month &&
        now.day == dateTime.day;

    final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour >= 12 ? 'PM' : 'AM';

    if (isToday) {
      return '$hour:$minute $period';
    }

    return '${dateTime.month}/${dateTime.day}/${dateTime.year}';
  }
}
