enum ChatMessageAuthor { user, assistant }

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.author,
    required this.text,
    required this.timestamp,
    this.includeInHistory = true,
    this.isError = false,
  });

  final String id;
  final ChatMessageAuthor author;
  final String text;
  final DateTime timestamp;
  final bool includeInHistory;
  final bool isError;

  bool get isFromUser => author == ChatMessageAuthor.user;

  factory ChatMessage.user(String text) {
    return ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      author: ChatMessageAuthor.user,
      text: text,
      timestamp: DateTime.now(),
    );
  }

  factory ChatMessage.assistant(
    String text, {
    bool includeInHistory = true,
    bool isError = false,
  }) {
    return ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      author: ChatMessageAuthor.assistant,
      text: text,
      timestamp: DateTime.now(),
      includeInHistory: includeInHistory,
      isError: isError,
    );
  }
}
