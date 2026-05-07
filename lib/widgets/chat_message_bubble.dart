import 'package:flutter/material.dart';

import '../models/chat_message.dart';

class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.onActionTap,
    required this.onHelpfulChanged,
  });

  final ChatMessage message;
  final ValueChanged<ChatActionType> onActionTap;
  final ValueChanged<bool> onHelpfulChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isUser
                    ? const Color(0xFF0A1F44)
                    : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 6),
                  bottomRight: Radius.circular(isUser ? 6 : 18),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                message.text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isUser ? Colors.white : const Color(0xFF0A1F44),
                  height: 1.45,
                ),
              ),
            ),
            if (!isUser && message.actions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final action in message.actions)
                    ActionChip(
                      label: Text(action.label),
                      avatar: Icon(
                        _iconFor(action.type),
                        size: 16,
                        color: const Color(0xFF0A1F44),
                      ),
                      onPressed: () => onActionTap(action.type),
                    ),
                ],
              ),
            ],
            if (!isUser) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Helpful?',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _FeedbackButton(
                    icon: Icons.thumb_up_alt_outlined,
                    selected: message.helpful == true,
                    onTap: () => onHelpfulChanged(true),
                  ),
                  const SizedBox(width: 6),
                  _FeedbackButton(
                    icon: Icons.thumb_down_alt_outlined,
                    selected: message.helpful == false,
                    onTap: () => onHelpfulChanged(false),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _iconFor(ChatActionType type) {
    switch (type) {
      case ChatActionType.openNearestStations:
        return Icons.near_me_rounded;
      case ChatActionType.openDirections:
        return Icons.directions_rounded;
      case ChatActionType.scanQr:
        return Icons.qr_code_scanner_rounded;
      case ChatActionType.openReport:
        return Icons.report_problem_rounded;
    }
  }
}

class _FeedbackButton extends StatelessWidget {
  const _FeedbackButton({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF3A86FF).withValues(alpha: 0.12)
              : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? const Color(0xFF3A86FF)
                : Colors.grey.shade300,
          ),
        ),
        child: Icon(
          icon,
          size: 16,
          color: selected ? const Color(0xFF3A86FF) : Colors.grey.shade600,
        ),
      ),
    );
  }
}
