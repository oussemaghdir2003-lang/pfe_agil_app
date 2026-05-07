import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/auth_service.dart';
import '../services/repair_workflow_service.dart';
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';

Color _repairStatusColor(String status) {
  switch (status) {
    case 'Pending':
      return const Color(0xFFFF3B3B);
    case 'In progress':
      return const Color(0xFFFF7A00);
    case 'Fixed':
      return const Color(0xFF00C48C);
    default:
      return Colors.grey;
  }
}

Color _tpeStatusColor(String status) {
  switch (status) {
    case 'Out of service':
      return const Color(0xFFFF3B3B);
    case 'In repair':
      return const Color(0xFFFF7A00);
    default:
      return Colors.grey;
  }
}

DateTime _sortDate(Map<String, dynamic> data) {
  final updatedAt = (data['updatedAt'] as Timestamp?)?.toDate();
  final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
  final startDate = (data['startDate'] as Timestamp?)?.toDate();
  return updatedAt ??
      createdAt ??
      startDate ??
      DateTime.fromMillisecondsSinceEpoch(0);
}

String _pluralize(int value, String label) {
  return '$value $label${value == 1 ? '' : 's'}';
}

class RepairsScreen extends StatelessWidget {
  const RepairsScreen({super.key});

  String? _resolveCurrentTechnicianId(List<QueryDocumentSnapshot> techDocs) {
    final currentUid = AuthService().currentUid;
    final currentName = RoleService.instance.displayName.trim().toLowerCase();

    for (final doc in techDocs) {
      final data = doc.data()! as Map<String, dynamic>;
      final userId = data['userId'] as String? ?? '';
      if (currentUid != null &&
          (doc.id == currentUid || userId == currentUid)) {
        return doc.id;
      }
    }

    for (final doc in techDocs) {
      final data = doc.data()! as Map<String, dynamic>;
      final name = (data['name'] as String? ?? '').trim().toLowerCase();
      if (name.isNotEmpty && name == currentName) {
        return doc.id;
      }
    }

    return null;
  }

  int _compareItems(_RepairBoardItem a, _RepairBoardItem b) {
    final aAssigned = a.technicianId.isNotEmpty ? 1 : 0;
    final bAssigned = b.technicianId.isNotEmpty ? 1 : 0;
    if (aAssigned != bAssigned) {
      return aAssigned.compareTo(bAssigned);
    }

    final aPriority = a.tpeStatus == 'Out of service' ? 0 : 1;
    final bPriority = b.tpeStatus == 'Out of service' ? 0 : 1;
    if (aPriority != bPriority) {
      return aPriority.compareTo(bPriority);
    }

    return a.tpeId.compareTo(b.tpeId);
  }

  Future<void> _showAssignDialog(
    BuildContext context, {
    required _RepairBoardItem item,
    required List<QueryDocumentSnapshot> techDocs,
    required Map<String, _TechWorkload> workloadByTech,
  }) async {
    String selectedTechId = item.technicianId;
    final estimatedController = TextEditingController(
      text: item.estimatedHours > 0 ? item.estimatedHours.toString() : '',
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text('Assign ${item.tpeId}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedTechId,
                  decoration: const InputDecoration(
                    labelText: 'Technician',
                    prefixIcon: Icon(Icons.engineering_rounded),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Unassigned'),
                    ),
                    ...techDocs.map((doc) {
                      final data = doc.data()! as Map<String, dynamic>;
                      final name = data['name'] as String? ?? doc.id;
                      final load =
                          workloadByTech[doc.id] ?? const _TechWorkload();
                      final loadText = load.assignedCount == 0
                          ? 'available'
                          : '${_pluralize(load.assignedCount, 'TPE')} - ${load.estimatedHours}h';

                      return DropdownMenuItem(
                        value: doc.id,
                        child: Text('$name ($loadText)'),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setDialogState(() => selectedTechId = value ?? '');
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: estimatedController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Estimated fix time (hours)',
                    prefixIcon: Icon(Icons.timer_outlined),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final estimatedHours =
                      int.tryParse(estimatedController.text.trim()) ?? 0;

                  await RepairWorkflowService.instance.assignTechnician(
                    tpeId: item.tpeId,
                    technicianId: selectedTechId,
                    estimatedHours: estimatedHours,
                  );

                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        selectedTechId.isEmpty
                            ? '${item.tpeId} moved back to the unassigned queue'
                            : '${item.tpeId} assignment updated',
                      ),
                    ),
                  );
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _markFixed(BuildContext context, _RepairBoardItem item) async {
    await RepairWorkflowService.instance.markFixed(
      tpeId: item.tpeId,
      repairId: item.repairId,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${item.tpeId} marked as fixed')));
  }

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(
        child: Text(
          'Firebase not configured.\nConnect Firebase to see repairs.',
          textAlign: TextAlign.center,
        ),
      );
    }

    final db = FirebaseFirestore.instance;
    final isAdmin = RoleService.instance.canAssignRepair;

    return StreamBuilder<QuerySnapshot>(
      stream: db.collection('tpes').snapshots(),
      builder: (context, tpeSnapshot) {
        if (tpeSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: LogoLoader());
        }

        return StreamBuilder<QuerySnapshot>(
          stream: db.collection('repairs').snapshots(),
          builder: (context, repairSnapshot) {
            if (repairSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: LogoLoader());
            }

            return StreamBuilder<QuerySnapshot>(
              stream: db.collection('technicians').orderBy('name').snapshots(),
              builder: (context, techSnapshot) {
                if (techSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: LogoLoader());
                }

                return StreamBuilder<QuerySnapshot>(
                  stream: db.collection('stations').snapshots(),
                  builder: (context, stationSnapshot) {
                    if (stationSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(child: LogoLoader());
                    }

                    final tpeDocs = tpeSnapshot.data?.docs ?? [];
                    final repairDocs = repairSnapshot.data?.docs ?? [];
                    final techDocs = techSnapshot.data?.docs ?? [];
                    final stationDocs = stationSnapshot.data?.docs ?? [];

                    final stationMap = <String, String>{};
                    for (final doc in stationDocs) {
                      final data = doc.data()! as Map<String, dynamic>;
                      stationMap[doc.id] = data['name'] as String? ?? doc.id;
                    }

                    final techMap = <String, String>{};
                    for (final doc in techDocs) {
                      final data = doc.data()! as Map<String, dynamic>;
                      techMap[doc.id] = data['name'] as String? ?? doc.id;
                    }

                    final myTechId = _resolveCurrentTechnicianId(techDocs);

                    final openRepairs =
                        repairDocs.where((doc) {
                          final data = doc.data()! as Map<String, dynamic>;
                          return (data['status'] as String? ?? '') != 'Fixed';
                        }).toList()..sort((a, b) {
                          final aData = a.data()! as Map<String, dynamic>;
                          final bData = b.data()! as Map<String, dynamic>;
                          return _sortDate(bData).compareTo(_sortDate(aData));
                        });

                    final openRepairByTpe = <String, QueryDocumentSnapshot>{};
                    for (final doc in openRepairs) {
                      final data = doc.data()! as Map<String, dynamic>;
                      final tpeId = data['tpeId'] as String? ?? '';
                      if (tpeId.isEmpty || openRepairByTpe.containsKey(tpeId)) {
                        continue;
                      }
                      openRepairByTpe[tpeId] = doc;
                    }

                    final workloadByTech = <String, _TechWorkload>{};
                    for (final doc in openRepairByTpe.values) {
                      final data = doc.data()! as Map<String, dynamic>;
                      final technicianId =
                          data['technicianId'] as String? ?? '';
                      if (technicianId.isEmpty) continue;

                      final stats = workloadByTech.putIfAbsent(
                        technicianId,
                        () => const _TechWorkload(),
                      );
                      workloadByTech[technicianId] = stats.copyWith(
                        assignedCount: stats.assignedCount + 1,
                        estimatedHours:
                            stats.estimatedHours +
                            ((data['estimatedTime'] as int?) ?? 0),
                      );
                    }

                    final items =
                        tpeDocs
                            .where((doc) {
                              final data = doc.data()! as Map<String, dynamic>;
                              return (data['status'] as String? ?? 'Active') !=
                                  'Active';
                            })
                            .map((doc) {
                              final data = doc.data()! as Map<String, dynamic>;
                              final tpeId = doc.id;
                              final repairDoc = openRepairByTpe[tpeId];
                              final repairData =
                                  repairDoc?.data()! as Map<String, dynamic>?;
                              final stationId =
                                  data['stationId'] as String? ?? '';

                              return _RepairBoardItem(
                                tpeId: tpeId,
                                stationName:
                                    stationMap[stationId] ?? 'Unknown station',
                                tpeStatus:
                                    data['status'] as String? ??
                                    'Out of service',
                                repairId: repairDoc?.id,
                                repairStatus:
                                    repairData?['status'] as String? ??
                                    'Pending',
                                technicianId:
                                    (repairData?['technicianId'] as String?) ??
                                    (data['technicianId'] as String? ?? ''),
                                estimatedHours:
                                    (repairData?['estimatedTime'] as int?) ?? 0,
                                notes: repairData?['notes'] as String? ?? '',
                              );
                            })
                            .toList()
                          ..sort(_compareItems);

                    final visibleItems = isAdmin
                        ? items
                        : items
                              .where((item) => item.technicianId == myTechId)
                              .toList();

                    final assignedItems = items
                        .where((item) => item.technicianId.isNotEmpty)
                        .toList();
                    final unassignedItems = items
                        .where((item) => item.technicianId.isEmpty)
                        .toList();
                    final totalEstimatedHours = assignedItems.fold<int>(
                      0,
                      (total, item) => total + item.estimatedHours,
                    );

                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _SummaryHeader(
                          title: isAdmin
                              ? 'Broken TPE Backlog'
                              : 'My Repair Queue',
                          subtitle: isAdmin
                              ? '${_pluralize(items.length, 'broken TPE')} need follow-up'
                              : myTechId == null
                              ? 'Your account is not linked to a technician profile yet'
                              : '${_pluralize(visibleItems.length, 'assigned TPE')} in your queue',
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _SummaryCard(
                              label: isAdmin ? 'Broken TPEs' : 'Assigned',
                              value:
                                  '${isAdmin ? items.length : visibleItems.length}',
                              color: const Color(0xFFFF3B3B),
                              icon: Icons.warning_amber_rounded,
                            ),
                            _SummaryCard(
                              label: isAdmin ? 'Assigned' : 'In Progress',
                              value: isAdmin
                                  ? '${assignedItems.length}'
                                  : '${visibleItems.where((item) => item.repairStatus == 'In progress').length}',
                              color: const Color(0xFFFF7A00),
                              icon: Icons.engineering_rounded,
                            ),
                            _SummaryCard(
                              label: isAdmin ? 'Unassigned' : 'Pending',
                              value: isAdmin
                                  ? '${unassignedItems.length}'
                                  : '${visibleItems.where((item) => item.repairStatus == 'Pending').length}',
                              color: const Color(0xFF3A86FF),
                              icon: Icons.inbox_outlined,
                            ),
                            _SummaryCard(
                              label: 'ETA Hours',
                              value:
                                  '${isAdmin ? totalEstimatedHours : visibleItems.fold<int>(0, (total, item) => total + item.estimatedHours)}h',
                              color: const Color(0xFF00C48C),
                              icon: Icons.timer_outlined,
                            ),
                          ],
                        ),
                        if (isAdmin) ...[
                          const SizedBox(height: 24),
                          _SummaryHeader(
                            title: 'Technician Workload',
                            subtitle:
                                'Use this to balance broken TPE assignments',
                          ),
                          const SizedBox(height: 12),
                          if (techDocs.isEmpty)
                            const _EmptyState(
                              icon: Icons.engineering_outlined,
                              title: 'No technicians available',
                              subtitle:
                                  'Approve or add technicians to start assigning repairs.',
                            )
                          else
                            ...techDocs.map((doc) {
                              final data = doc.data()! as Map<String, dynamic>;
                              final name = data['name'] as String? ?? doc.id;
                              final load =
                                  workloadByTech[doc.id] ??
                                  const _TechWorkload();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _TechnicianLoadCard(
                                  name: name,
                                  assignedCount: load.assignedCount,
                                  estimatedHours: load.estimatedHours,
                                ),
                              );
                            }),
                        ],
                        const SizedBox(height: 24),
                        if (visibleItems.isEmpty)
                          _EmptyState(
                            icon: isAdmin
                                ? Icons.build_circle_outlined
                                : Icons.check_circle_outline_rounded,
                            title: isAdmin
                                ? 'No broken TPEs right now'
                                : myTechId == null
                                ? 'No technician profile linked'
                                : 'No assigned repairs right now',
                            subtitle: isAdmin
                                ? 'Broken or in-repair TPEs will appear here automatically.'
                                : myTechId == null
                                ? 'Approve your technician account first or link a technician record to this user.'
                                : 'New TPE assignments will appear here.',
                          )
                        else
                          ...visibleItems.map((item) {
                            final technicianName = item.technicianId.isEmpty
                                ? 'Unassigned'
                                : (techMap[item.technicianId] ??
                                      item.technicianId);
                            final canMarkFixed =
                                item.repairId != null &&
                                item.technicianId.isNotEmpty &&
                                (isAdmin || item.technicianId == myTechId);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _RepairBoardCard(
                                item: item,
                                technicianName: technicianName,
                                onAssign: isAdmin
                                    ? () => _showAssignDialog(
                                        context,
                                        item: item,
                                        techDocs: techDocs,
                                        workloadByTech: workloadByTech,
                                      )
                                    : null,
                                onMarkFixed: canMarkFixed
                                    ? () => _markFixed(context, item)
                                    : null,
                              ),
                            );
                          }),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _RepairBoardItem {
  const _RepairBoardItem({
    required this.tpeId,
    required this.stationName,
    required this.tpeStatus,
    required this.repairId,
    required this.repairStatus,
    required this.technicianId,
    required this.estimatedHours,
    required this.notes,
  });

  final String tpeId;
  final String stationName;
  final String tpeStatus;
  final String? repairId;
  final String repairStatus;
  final String technicianId;
  final int estimatedHours;
  final String notes;
}

class _TechWorkload {
  const _TechWorkload({this.assignedCount = 0, this.estimatedHours = 0});

  final int assignedCount;
  final int estimatedHours;

  _TechWorkload copyWith({int? assignedCount, int? estimatedHours}) {
    return _TechWorkload(
      assignedCount: assignedCount ?? this.assignedCount,
      estimatedHours: estimatedHours ?? this.estimatedHours,
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 12),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TechnicianLoadCard extends StatelessWidget {
  const _TechnicianLoadCard({
    required this.name,
    required this.assignedCount,
    required this.estimatedHours,
  });

  final String name;
  final int assignedCount;
  final int estimatedHours;

  @override
  Widget build(BuildContext context) {
    final busy = assignedCount > 0;
    final statusColor = busy
        ? const Color(0xFFFF7A00)
        : const Color(0xFF00C48C);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                busy ? Icons.engineering_rounded : Icons.check_circle_rounded,
                color: statusColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    busy
                        ? '${_pluralize(assignedCount, 'TPE')} in charge - ${estimatedHours}h estimated'
                        : 'Available for new assignments',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                busy ? 'Busy' : 'Available',
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RepairBoardCard extends StatelessWidget {
  const _RepairBoardCard({
    required this.item,
    required this.technicianName,
    required this.onAssign,
    required this.onMarkFixed,
  });

  final _RepairBoardItem item;
  final String technicianName;
  final VoidCallback? onAssign;
  final VoidCallback? onMarkFixed;

  @override
  Widget build(BuildContext context) {
    final tpeColor = _tpeStatusColor(item.tpeStatus);
    final repairColor = _repairStatusColor(item.repairStatus);

    return Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border(left: BorderSide(color: tpeColor, width: 4)),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.tpeId,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                _StatusPill(label: item.tpeStatus, color: tpeColor),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              item.stationName,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoChip(
                  icon: Icons.flag_outlined,
                  label: item.repairStatus,
                  color: repairColor,
                ),
                _InfoChip(
                  icon: Icons.engineering_rounded,
                  label: technicianName,
                  color: item.technicianId.isEmpty
                      ? const Color(0xFF3A86FF)
                      : const Color(0xFFFF7A00),
                ),
                _InfoChip(
                  icon: Icons.timer_outlined,
                  label: item.estimatedHours > 0
                      ? '${item.estimatedHours}h ETA'
                      : 'ETA not set',
                  color: const Color(0xFF00C48C),
                ),
              ],
            ),
            if (item.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                item.notes,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onAssign != null) ...[
                  OutlinedButton.icon(
                    onPressed: onAssign,
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: Text(
                      item.technicianId.isEmpty ? 'Assign' : 'Reassign',
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                FilledButton.icon(
                  onPressed: onMarkFixed,
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Mark Fixed'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF00C48C),
                    disabledBackgroundColor: Colors.grey.shade300,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          children: [
            Icon(icon, size: 60, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
