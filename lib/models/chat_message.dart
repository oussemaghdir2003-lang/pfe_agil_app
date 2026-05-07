import 'dart:convert';

enum ChatRole { user, assistant }

enum ChatActionType {
  openNearestStations,
  openDirections,
  scanQr,
  openReport,
}

class ChatAction {
  const ChatAction({
    required this.type,
    required this.label,
  });

  final ChatActionType type;
  final String label;

  factory ChatAction.fromMap(Map<String, dynamic> map) {
    return ChatAction(
      type: ChatActionType.values.firstWhere(
        (value) => value.name == map['type'],
        orElse: () => ChatActionType.openNearestStations,
      ),
      label: map['label'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type.name,
      'label': label,
    };
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    this.actions = const [],
    this.helpful,
  });

  final String id;
  final ChatRole role;
  final String text;
  final DateTime createdAt;
  final List<ChatAction> actions;
  final bool? helpful;

  bool get isUser => role == ChatRole.user;

  ChatMessage copyWith({
    String? id,
    ChatRole? role,
    String? text,
    DateTime? createdAt,
    List<ChatAction>? actions,
    bool? helpful,
    bool clearHelpful = false,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      actions: actions ?? this.actions,
      helpful: clearHelpful ? null : (helpful ?? this.helpful),
    );
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'] as String? ?? '',
      role: (map['role'] as String? ?? 'assistant') == 'user'
          ? ChatRole.user
          : ChatRole.assistant,
      text: map['text'] as String? ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      actions: (map['actions'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(ChatAction.fromMap)
          .toList(),
      helpful: map['helpful'] as bool?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'role': role.name,
      'text': text,
      'createdAt': createdAt.toIso8601String(),
      'actions': actions.map((action) => action.toMap()).toList(),
      'helpful': helpful,
    };
  }

  static String encodeList(List<ChatMessage> messages) {
    return jsonEncode(messages.map((message) => message.toMap()).toList());
  }

  static List<ChatMessage> decodeList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ChatMessage.fromMap)
        .toList();
  }
}
