import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../models/alert.dart';
import '../models/app_user.dart';
import '../services/alert_service.dart';
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';
import 'tpe_detail_screen.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          StreamBuilder<int>(
            stream: AlertService.instance.unreadCountStream(),
            builder: (context, snap) {
              final unread = snap.data ?? 0;
              if (unread == 0) return const SizedBox.shrink();
              return TextButton.icon(
                onPressed: () => AlertService.instance.markAllRead(),
                icon: const Icon(Icons.done_all_rounded,
                    size: 18, color: Colors.white70),
                label: const Text('Read all',
                    style: TextStyle(color: Colors.white70)),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (val) {
              if (val == 'clear') {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Clear All Alerts'),
                    content: const Text(
                        'Delete all alerts? This cannot be undone.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () async {
                          await AlertService.instance.clearAll();
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                        },
                        style:
                            FilledButton.styleFrom(backgroundColor: Colors.red),
                        child: const Text('Clear All'),
                      ),
                    ],
                  ),
                );
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    Icon(Icons.delete_sweep_rounded, size: 20, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Clear all', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: !firebaseReady
          ? const Center(child: Text('Firebase not configured.'))
          : StreamBuilder<List<AppAlert>>(
              stream: AlertService.instance.alertsStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: LogoLoader());
                }

                final alerts = snapshot.data ?? [];
                if (alerts.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.notifications_none_rounded,
                            size: 64, color: theme.colorScheme.outline),
                        const SizedBox(height: 16),
                        Text('No alerts',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            )),
                        const SizedBox(height: 4),
                        Text(
                            RoleService.instance.role != UserRole.client
                                ? 'Alerts appear when TPEs go offline, repairs are overdue, or clients submit reports'
                                : 'You will see new community reports from other clients here',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            )),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: alerts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final alert = alerts[index];
                    return _AlertCard(alert: alert);
                  },
                );
              },
            ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  final AppAlert alert;
  const _AlertCard({required this.alert});

  Color get _color => alert.type == AlertType.tpeOffline
      ? const Color(0xFFFF3B3B)
      : alert.type == AlertType.clientReport
          ? const Color(0xFF3A86FF)
          : const Color(0xFFFF7A00);

  IconData get _icon => alert.type == AlertType.tpeOffline
      ? Icons.power_off_rounded
      : alert.type == AlertType.clientReport
          ? Icons.forum_rounded
          : Icons.schedule_rounded;

  String get _typeLabel {
    switch (alert.type) {
      case AlertType.tpeOffline:
        return 'TPE Offline';
      case AlertType.repairOverdue:
        return 'Repair Overdue';
      case AlertType.clientReport:
        return 'Client Report';
      case AlertType.maintenanceUpdate:
        return 'Maintenance';
      case AlertType.tpeStale:
        return 'TPE Stale';
      case AlertType.repairEscalated:
        return 'Repair Escalated';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dismissible(
      key: ValueKey(alert.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => AlertService.instance.deleteAlert(alert.id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_rounded, color: Colors.red),
      ),
      child: Card(
        color: alert.read ? null : _color.withValues(alpha: 0.04),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openTpe(context),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_icon, color: _color, size: 22),
                ),
                const SizedBox(width: 12),
                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _color.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _typeLabel,
                              style: TextStyle(
                                color: _color,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _timeAgo(alert.createdAt),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        alert.message,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: alert.read ? FontWeight.w400 : FontWeight.w600,
                          color: alert.read
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (alert.tpeId.isNotEmpty) ...[
                            Icon(
                              Icons.tag_rounded,
                              size: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              alert.tpeId,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Icon(Icons.local_gas_station_rounded,
                              size: 12,
                              color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              alert.stationName,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Unread dot
                if (!alert.read) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openTpe(BuildContext context) async {
    // Mark as read
    if (!alert.read) {
      AlertService.instance.markRead(alert.id);
    }

    if (alert.type == AlertType.clientReport && alert.tpeId.isEmpty) {
      return;
    }

    // Resolve station name
    String stationName = alert.stationName;
    if (stationName.isEmpty) {
      try {
        final tpeDoc = await FirebaseFirestore.instance
            .collection('tpes')
            .doc(alert.tpeId)
            .get();
        final stationId =
            (tpeDoc.data()?['stationId'] as String?) ?? '';
        if (stationId.isNotEmpty) {
          final stationDoc = await FirebaseFirestore.instance
              .collection('stations')
              .doc(stationId)
              .get();
          stationName =
              (stationDoc.data()?['name'] as String?) ?? 'Unknown station';
        }
      } catch (_) {}
    }

    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TpeDetailScreen(
          tpeId: alert.tpeId,
          stationName: stationName,
        ),
      ),
    );
  }

  static String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}
