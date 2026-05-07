import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat_message.dart';

class AgilAssistantHistoryService {
  AgilAssistantHistoryService._();

  static final instance = AgilAssistantHistoryService._();

  static const _storageKey = 'agil_assistant_history_v1';

  Future<List<ChatMessage>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <ChatMessage>[];
    }

    try {
      return ChatMessage.decodeList(raw);
    } catch (_) {
      return const <ChatMessage>[];
    }
  }

  Future<void> saveHistory(List<ChatMessage> messages) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, ChatMessage.encodeList(messages));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
