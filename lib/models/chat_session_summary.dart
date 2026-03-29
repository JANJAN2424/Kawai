class ChatSessionSummary {
  const ChatSessionSummary({
    required this.id,
    required this.title,
    required this.messageCount,
    required this.lastMessageAt,
  });

  final String id;
  final String title;
  final int messageCount;
  final DateTime lastMessageAt;

  String get displayTitle {
    final trimmed = title.trim();
    return trimmed.isEmpty ? 'New Chat' : trimmed;
  }

  factory ChatSessionSummary.fromMap(Map<String, dynamic> map) {
    return ChatSessionSummary(
      id: (map['id'] as String? ?? '').trim(),
      title: (map['title'] as String? ?? 'New Chat').trim(),
      messageCount: map['messageCount'] as int? ?? 0,
      lastMessageAt: map['lastMessageAt'] as DateTime? ?? DateTime.now(),
    );
  }
}
