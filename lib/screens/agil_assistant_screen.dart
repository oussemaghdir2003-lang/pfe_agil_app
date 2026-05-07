import 'dart:math';

import 'package:flutter/material.dart';

import '../models/chat_message.dart';
import '../services/agil_assistant_history_service.dart';
import '../services/chat_service.dart';
import '../services/station_navigation_service.dart';
import '../widgets/chat_message_bubble.dart';
import 'nearest_stations_screen.dart';
import 'qr_scanner_screen.dart';
import 'report_issue_screen.dart';

class AgilAssistantScreen extends StatefulWidget {
  const AgilAssistantScreen({super.key});

  @override
  State<AgilAssistantScreen> createState() => _AgilAssistantScreenState();
}

class _AgilAssistantScreenState extends State<AgilAssistantScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _historyService = AgilAssistantHistoryService.instance;
  final _chatService = ChatService.instance;

  List<ChatMessage> _messages = [];
  bool _loadingHistory = true;
  bool _isTyping = false;
  AssistantLanguage _language = AssistantLanguage.auto;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final savedMessages = await _historyService.loadHistory();

    if (!mounted) return;
    setState(() {
      _messages = savedMessages.isEmpty
          ? [
              ChatMessage(
                id: _newId(),
                role: ChatRole.assistant,
                text:
                    'Hello! I am your AGIL Assistant. Ask me about TPE issues, stations, directions, or safe car help.',
                createdAt: DateTime.now(),
                actions: const [
                  ChatAction(
                    type: ChatActionType.openNearestStations,
                    label: 'Find nearest station',
                  ),
                  ChatAction(
                    type: ChatActionType.openReport,
                    label: 'Report problem',
                  ),
                ],
              ),
            ]
          : savedMessages;
      _loadingHistory = false;
    });
    _scrollToBottom();
  }

  Future<void> _sendMessage([String? preset]) async {
    final text = (preset ?? _messageController.text).trim();
    if (text.isEmpty || _isTyping) return;

    _messageController.clear();
    final previousMessages = [..._messages];
    final userMessage = ChatMessage(
      id: _newId(),
      role: ChatRole.user,
      text: text,
      createdAt: DateTime.now(),
    );

    setState(() {
      _messages = [..._messages, userMessage];
      _isTyping = true;
    });
    _scrollToBottom();
    await _historyService.saveHistory(_messages);

    try {
      final reply = await _chatService.sendMessage(
        history: previousMessages,
        userMessage: text,
        language: _language,
      );

      if (!mounted) return;
      final assistantMessage = ChatMessage(
        id: _newId(),
        role: ChatRole.assistant,
        text: reply.message,
        createdAt: DateTime.now(),
        actions: reply.actions,
      );

      setState(() {
        _messages = [..._messages, assistantMessage];
        _isTyping = false;
      });
      await _historyService.saveHistory(_messages);
      _scrollToBottom();
    } catch (error) {
      if (!mounted) return;
      final assistantMessage = ChatMessage(
        id: _newId(),
        role: ChatRole.assistant,
        text:
            'Sorry, I could not reach the assistant right now. Please try again in a moment.',
        createdAt: DateTime.now(),
      );

      setState(() {
        _messages = [..._messages, assistantMessage];
        _isTyping = false;
      });
      await _historyService.saveHistory(_messages);
      _scrollToBottom();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    }
  }

  Future<void> _handleAction(ChatActionType action) async {
    try {
      switch (action) {
        case ChatActionType.openNearestStations:
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NearestStationsScreen()),
          );
          break;
        case ChatActionType.openDirections:
          await StationNavigationService.instance
              .openDirectionsToNearestRecommendedStation();
          break;
        case ChatActionType.scanQr:
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const QrScannerScreen()),
          );
          break;
        case ChatActionType.openReport:
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ReportIssueScreen()),
          );
          break;
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    }
  }

  Future<void> _clearHistory() async {
    await _historyService.clear();
    if (!mounted) return;

    setState(() {
      _messages = [
        ChatMessage(
          id: _newId(),
          role: ChatRole.assistant,
          text:
              'History cleared. Ask me anything about AGIL stations, TPE problems, directions, or safe car help.',
          createdAt: DateTime.now(),
        ),
      ];
    });
    await _historyService.saveHistory(_messages);
  }

  Future<void> _setHelpful(String messageId, bool helpful) async {
    setState(() {
      _messages = _messages
          .map(
            (message) => message.id == messageId
                ? message.copyWith(helpful: helpful)
                : message,
          )
          .toList();
    });
    await _historyService.saveHistory(_messages);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  String _newId() {
    final random = Random();
    return '${DateTime.now().microsecondsSinceEpoch}-${random.nextInt(99999)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AGIL Assistant'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'clear') {
                _clearHistory();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded),
                    SizedBox(width: 8),
                    Text('Clear chat'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _AssistantHeader(
            language: _language,
            onLanguageChanged: (value) {
              setState(() => _language = value);
            },
            onQuickPrompt: _sendMessage,
          ),
          Expanded(
            child: _loadingHistory
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    itemCount: _messages.length + (_isTyping ? 1 : 0),
                    separatorBuilder: (context, _) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      if (_isTyping && index == _messages.length) {
                        return const _TypingBubble();
                      }

                      final message = _messages[index];
                      return ChatMessageBubble(
                        message: message,
                        onActionTap: _handleAction,
                        onHelpfulChanged: (helpful) =>
                            _setHelpful(message.id, helpful),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      textInputAction: TextInputAction.send,
                      minLines: 1,
                      maxLines: 4,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Ask about TPE, stations, directions...',
                        prefixIcon: Icon(Icons.smart_toy_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 54,
                    height: 54,
                    child: FilledButton(
                      onPressed: _isTyping ? null : _sendMessage,
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isTyping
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
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantHeader extends StatelessWidget {
  const _AssistantHeader({
    required this.language,
    required this.onLanguageChanged,
    required this.onQuickPrompt,
  });

  final AssistantLanguage language;
  final ValueChanged<AssistantLanguage> onLanguageChanged;
  final ValueChanged<String> onQuickPrompt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A1F44), Color(0xFF1A3A6B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fast help for AGIL stations, TPE issues, directions, and safe car questions.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white70,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<AssistantLanguage>(
              segments: const [
                ButtonSegment(
                  value: AssistantLanguage.auto,
                  label: Text('Auto'),
                  icon: Icon(Icons.translate_rounded),
                ),
                ButtonSegment(
                  value: AssistantLanguage.french,
                  label: Text('FR'),
                ),
                ButtonSegment(
                  value: AssistantLanguage.arabic,
                  label: Text('AR'),
                ),
              ],
              selected: {language},
              onSelectionChanged: (value) =>
                  onLanguageChanged(value.first),
              style: ButtonStyle(
                backgroundColor: WidgetStatePropertyAll(
                  Colors.white.withValues(alpha: 0.08),
                ),
                foregroundColor: const WidgetStatePropertyAll(Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _QuickPromptChip(
                icon: Icons.near_me_rounded,
                label: 'Find nearest station',
                onTap: () => onQuickPrompt('Find the nearest working station'),
              ),
              _QuickPromptChip(
                icon: Icons.qr_code_scanner_rounded,
                label: 'TPE not working',
                onTap: () => onQuickPrompt('My TPE is not working'),
              ),
              _QuickPromptChip(
                icon: Icons.report_problem_rounded,
                label: 'Report problem',
                onTap: () => onQuickPrompt('I need to report a problem'),
              ),
              _QuickPromptChip(
                icon: Icons.car_repair_rounded,
                label: 'Car issue',
                onTap: () => onQuickPrompt('I have a car issue'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickPromptChip extends StatelessWidget {
  const _QuickPromptChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: const Color(0xFF0A1F44)),
      label: Text(label),
      backgroundColor: Colors.white,
      onPressed: onTap,
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Dot(),
            SizedBox(width: 4),
            _Dot(delay: 120),
            SizedBox(width: 4),
            _Dot(delay: 240),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({this.delay = 0});

  final int delay;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      lowerBound: 0.35,
      upperBound: 1,
    );
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) {
        _controller.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: const Color(0xFF3A86FF).withValues(alpha: 0.9),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
