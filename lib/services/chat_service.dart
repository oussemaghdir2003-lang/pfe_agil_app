import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/chat_message.dart';

enum AssistantLanguage { auto, french, arabic }

class ChatReply {
  const ChatReply({
    required this.message,
    this.actions = const [],
  });

  final String message;
  final List<ChatAction> actions;
}

class ChatService {
  ChatService._();

  static final instance = ChatService._();

  static const _apiKey = String.fromEnvironment('OPENAI_API_KEY');
  static const _endpoint = 'https://api.openai.com/v1/chat/completions';
  static const _model = 'gpt-4o-mini';
  static const _timeout = Duration(seconds: 20);

  static const systemPrompt = '''
You are an AI assistant for AGIL gas stations.

Your role is to help users with:
- TPE problems (card rejected, payment failed, machine not working)
- Gas station services (fuel, oil availability)
- Finding nearest working station
- Basic car issues (battery, overheating, etc.)

Rules:
- Keep answers short, clear, and practical
- If TPE issue -> suggest scanning QR code
- If station issue -> suggest reporting it
- If location needed -> suggest nearest station
- Do NOT give dangerous mechanical advice
- If unsure -> recommend contacting a technician

Always prioritize helpful and safe answers.
''';

  Future<ChatReply> sendMessage({
    required List<ChatMessage> history,
    required String userMessage,
    required AssistantLanguage language,
  }) async {
    final actions = inferActions(userMessage);

    if (_apiKey.isEmpty) {
      return ChatReply(
        message: _buildFallbackReply(userMessage, language),
        actions: actions,
      );
    }

    final recentHistory = history.length > 10
        ? history.sublist(history.length - 10)
        : history;

    try {
      final response = await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_apiKey',
            },
            body: jsonEncode({
              'model': _model,
              'messages': [
                {
                  'role': 'system',
                  'content': _buildSystemPrompt(language),
                },
                for (final item in recentHistory)
                  {
                    'role': item.role.name,
                    'content': item.text,
                  },
                {
                  'role': 'user',
                  'content': userMessage,
                },
              ],
              'temperature': 0.4,
              'max_tokens': 180,
            }),
          )
          .timeout(_timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final details = _extractErrorMessage(response.body);
        throw Exception(
          details.isEmpty
              ? 'OpenAI request failed (${response.statusCode}).'
              : 'OpenAI request failed (${response.statusCode}): $details',
        );
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final message = _extractAssistantMessage(data);
      if (message.isEmpty) {
        throw Exception('OpenAI returned an empty response.');
      }

      return ChatReply(
        message: message,
        actions: actions,
      );
    } catch (_) {
      return ChatReply(
        message: _buildFallbackReply(userMessage, language),
        actions: actions,
      );
    }
  }

  List<ChatAction> inferActions(String message) {
    final input = message.toLowerCase();
    final actions = <ChatAction>[];

    if (input.contains('nearest') ||
        input.contains('closest') ||
        input.contains('station proche') ||
        input.contains('station la plus proche') ||
        input.contains('اقرب') ||
        input.contains('أقرب')) {
      actions.add(
        const ChatAction(
          type: ChatActionType.openNearestStations,
          label: 'Find nearest station',
        ),
      );
    }

    if (input.contains('direction') ||
        input.contains('navigate') ||
        input.contains('itineraire') ||
        input.contains('itinéraire') ||
        input.contains('route') ||
        input.contains('اتجاه')) {
      actions.add(
        const ChatAction(
          type: ChatActionType.openDirections,
          label: 'Open directions',
        ),
      );
    }

    if (input.contains('tpe') ||
        input.contains('payment failed') ||
        input.contains('card rejected') ||
        input.contains('not working') ||
        input.contains('paiement') ||
        input.contains('carte')) {
      actions.add(
        const ChatAction(
          type: ChatActionType.scanQr,
          label: 'Scan TPE QR',
        ),
      );
    }

    if (input.contains('report') ||
        input.contains('problem') ||
        input.contains('issue') ||
        input.contains('signaler') ||
        input.contains('panne') ||
        input.contains('بلاغ')) {
      actions.add(
        const ChatAction(
          type: ChatActionType.openReport,
          label: 'Report problem',
        ),
      );
    }

    return actions;
  }

  String _buildSystemPrompt(AssistantLanguage language) {
    switch (language) {
      case AssistantLanguage.french:
        return '$systemPrompt\nRespond in French.';
      case AssistantLanguage.arabic:
        return '$systemPrompt\nRespond in Arabic.';
      case AssistantLanguage.auto:
        return '$systemPrompt\nReply in the same language as the user when possible.';
    }
  }

  String _extractAssistantMessage(Map<String, dynamic> data) {
    final choices = data['choices'];
    if (choices is! List || choices.isEmpty) {
      return '';
    }

    final firstChoice = choices.first;
    if (firstChoice is! Map<String, dynamic>) {
      return '';
    }

    final message = firstChoice['message'];
    if (message is! Map<String, dynamic>) {
      return '';
    }

    final content = message['content'];
    if (content is String) {
      return content.trim();
    }

    if (content is List) {
      final textParts = content
          .whereType<Map<String, dynamic>>()
          .map((part) => part['text'] as String?)
          .whereType<String>()
          .join('\n')
          .trim();
      return textParts;
    }

    return '';
  }

  String _extractErrorMessage(String rawBody) {
    try {
      final data = jsonDecode(rawBody) as Map<String, dynamic>;
      final error = data['error'];
      if (error is Map<String, dynamic>) {
        return error['message'] as String? ?? '';
      }
    } catch (_) {
      // Ignore malformed responses and return empty details.
    }
    return '';
  }

  String _buildFallbackReply(String message, AssistantLanguage language) {
    final input = message.toLowerCase();

    if (_looksArabic(input) || language == AssistantLanguage.arabic) {
      if (input.contains('tpe') || input.contains('دفع') || input.contains('بطاقة')) {
        return 'إذا كانت المشكلة في جهاز TPE، امسح رمز QR الخاص به ثم أرسل بلاغا قصيرا. إذا استمرت المشكلة، تواصل مع تقني أو جرّب محطة أخرى.';
      }
      if (input.contains('اقرب') || input.contains('أقرب') || input.contains('محطة')) {
        return 'يمكنني مساعدتك في العثور على أقرب محطة عاملة أو فتح الاتجاهات مباشرة.';
      }
      if (input.contains('سيارة') || input.contains('محرك') || input.contains('بطارية')) {
        return 'سأعطيك نصيحة آمنة فقط: إذا كان هناك دخان أو تسرب أو حرارة مرتفعة أو ضوء تحذير أحمر، توقف واطلب مساعدة مختص.';
      }
      return 'أنا مساعد AGIL. أساعد في مشاكل TPE، خدمات المحطة، أقرب محطة، ونصائح سيارة آمنة.';
    }

    if (language == AssistantLanguage.french ||
        input.contains('bonjour') ||
        input.contains('station') ||
        input.contains('panne') ||
        input.contains('itin')) {
      if (input.contains('tpe') || input.contains('paiement') || input.contains('carte')) {
        return 'Pour un probleme TPE, scannez le QR du terminal puis envoyez un signalement court. Si le souci continue, contactez un technicien ou essayez un autre terminal.';
      }
      if (input.contains('proche') || input.contains('itin') || input.contains('direction')) {
        return 'Je peux vous aider a trouver la station AGIL la plus proche ou ouvrir directement les directions.';
      }
      if (input.contains('voiture') || input.contains('moteur') || input.contains('batterie')) {
        return 'Je donne seulement un conseil simple et sur: si voyant rouge, fumee, fuite ou surchauffe, arretez-vous et contactez un technicien.';
      }
      return 'Je suis l assistant AGIL. Je peux aider pour les TPE, les services en station, la station la plus proche et des conseils auto simples et surs.';
    }

    if (input.contains('tpe') ||
        input.contains('payment') ||
        input.contains('card') ||
        input.contains('rejected')) {
      return 'If the TPE has an issue, scan its QR code first and send a short report. If payment still fails, try another terminal or contact station staff.';
    }

    if (input.contains('nearest') ||
        input.contains('direction') ||
        input.contains('map')) {
      return 'I can help you find the nearest working AGIL station or open directions right away.';
    }

    if (input.contains('car') ||
        input.contains('engine') ||
        input.contains('battery') ||
        input.contains('oil') ||
        input.contains('overheat')) {
      return 'I can only give safe general help: if you notice smoke, overheating, fuel leaks, or a red warning light, stop driving and contact a technician.';
    }

    return 'I can help with TPE issues, station services, nearest AGIL stations, directions, and safe car advice. Tell me what you need.';
  }

  bool _looksArabic(String input) {
    final arabicRegex = RegExp(r'[\u0600-\u06FF]');
    return arabicRegex.hasMatch(input);
  }
}
