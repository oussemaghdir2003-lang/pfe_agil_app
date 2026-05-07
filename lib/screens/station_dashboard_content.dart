import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/repair_workflow_service.dart';
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';
import 'tpe_detail_screen.dart';

class StationDashboardContent extends StatelessWidget {
  const StationDashboardContent({super.key});

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(
        child: Text(
          'Firebase not configured.\nConnect Firebase to see data.',
          textAlign: TextAlign.center,
        ),
      );
    }

    final theme = Theme.of(context);
    final db = FirebaseFirestore.instance;

    return StreamBuilder<QuerySnapshot>(
      stream: db.collection('stations').snapshots(),
      builder: (context, stationSnap) {
        if (stationSnap.connectionState == ConnectionState.waiting) {
          return const Center(child: LogoLoader());
        }

        final stationDocs = stationSnap.data?.docs ?? [];

        return StreamBuilder<QuerySnapshot>(
          stream: db.collection('tpes').snapshots(),
          builder: (context, tpeSnap) {
            if (tpeSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: LogoLoader());
            }

            final tpeDocs = tpeSnap.data?.docs ?? [];
            final total = tpeDocs.length;
            final active = tpeDocs.where((d) => d['status'] == 'Active').length;
            final inRepair = tpeDocs
                .where((d) => d['status'] == 'In repair')
                .length;
            final outOfService = tpeDocs
                .where((d) => d['status'] == 'Out of service')
                .length;

            // Build station name map
            final stationMap = <String, String>{};
            for (final doc in stationDocs) {
              stationMap[doc.id] =
                  (doc.data()! as Map<String, dynamic>)['name'] as String? ??
                  doc.id;
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Welcome banner ──────────────────────
                  _ChefBanner(
                    theme: theme,
                    stationCount: stationDocs.length,
                    tpeCount: total,
                  ),
                  const SizedBox(height: 24),

                  // ── Status summary ─────────────────────
                  _Label(theme: theme, title: 'TPE Status'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _StatusChip(
                          label: 'Active',
                          count: active,
                          color: const Color(0xFF00C48C),
                          icon: Icons.check_circle_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatusChip(
                          label: 'In Repair',
                          count: inRepair,
                          color: const Color(0xFFFF7A00),
                          icon: Icons.build_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatusChip(
                          label: 'Out of Service',
                          count: outOfService,
                          color: const Color(0xFFFF3B3B),
                          icon: Icons.cancel_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ── TPE List (view + report) ───────────
                  _Label(theme: theme, title: 'All TPEs'),
                  const SizedBox(height: 12),
                  if (tpeDocs.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 32),
                        child: Column(
                          children: [
                            Icon(
                              Icons.point_of_sale_outlined,
                              size: 64,
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.3),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No TPEs found',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ...tpeDocs.map((doc) {
                    final data = doc.data()! as Map<String, dynamic>;
                    final status = data['status'] as String? ?? 'Unknown';
                    final stationId = data['stationId'] as String? ?? '';
                    final stationName = stationMap[stationId] ?? stationId;
                    final color = _tpeStatusColor(status);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TpeDetailScreen(
                                tpeId: doc.id,
                                stationName: stationName,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.point_of_sale_rounded,
                                    color: color,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        doc.id,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        stationName,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: color.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        status,
                                        style: TextStyle(
                                          color: color,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (status != 'Active') ...[
                                      const SizedBox(height: 4),
                                      InkWell(
                                        onTap: () => _showReportDialog(
                                          context,
                                          doc.id,
                                          status,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.flag_rounded,
                                              size: 14,
                                              color:
                                                  theme.colorScheme.secondary,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Report',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    theme.colorScheme.secondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),

                  // ── Out-of-service attention ───────────
                  if (outOfService > 0) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEBEB),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFFF3B3B).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: Color(0xFFFF3B3B),
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Attention',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFFF3B3B),
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '$outOfService TPE(s) are out of service',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: const Color(
                                      0xFFFF3B3B,
                                    ).withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  static Color _tpeStatusColor(String status) {
    switch (status) {
      case 'Active':
        return const Color(0xFF00C48C);
      case 'In repair':
        return const Color(0xFFFF7A00);
      case 'Out of service':
        return const Color(0xFFFF3B3B);
      default:
        return Colors.grey;
    }
  }

  static void _showReportDialog(
    BuildContext context,
    String tpeId,
    String currentStatus,
  ) {
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFF3B3B).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.flag_rounded,
                color: Color(0xFFFF3B3B),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text('Report Issue'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TPE: $tpeId',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Current status: $currentStatus',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Issue Description',
                  hintText: 'Describe the problem...',
                  prefixIcon: Icon(Icons.description_outlined),
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF3B3B),
            ),
            onPressed: () async {
              // Mark TPE as in repair
              await FirebaseFirestore.instance
                  .collection('tpes')
                  .doc(tpeId)
                  .update({
                    'status': 'In repair',
                    'updatedAt': FieldValue.serverTimestamp(),
                  });

              await RepairWorkflowService.instance.ensureOpenRepairForBrokenTpe(
                tpeId: tpeId,
                notes: notesController.text.trim(),
              );

              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Submit Report'),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════

class _ChefBanner extends StatelessWidget {
  final ThemeData theme;
  final int stationCount;
  final int tpeCount;

  const _ChefBanner({
    required this.theme,
    required this.stationCount,
    required this.tpeCount,
  });

  @override
  Widget build(BuildContext context) {
    final name = RoleService.instance.displayName;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF00C48C), Color(0xFF00D9A0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00C48C).withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.store_rounded, color: Colors.white70, size: 28),
              const SizedBox(width: 10),
              Text(
                'Welcome, $name',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Station Overview · $tpeCount TPEs across $stationCount station(s)',
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final ThemeData theme;
  final String title;

  const _Label({required this.theme, required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: theme.colorScheme.primary,
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _StatusChip({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              '$count',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
