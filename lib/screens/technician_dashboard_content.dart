import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/auth_service.dart';
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';

class TechnicianDashboardContent extends StatelessWidget {
  const TechnicianDashboardContent({super.key});

  String? _resolveMyTechId(List<QueryDocumentSnapshot> techDocs) {
    final currentUid = AuthService().currentUid;
    final myName = RoleService.instance.displayName.trim().toLowerCase();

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
      if (name.isNotEmpty && name == myName) {
        return doc.id;
      }
    }

    return null;
  }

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
      stream: db.collection('technicians').snapshots(),
      builder: (context, techSnapshot) {
        if (techSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: LogoLoader());
        }

        final techDocs = techSnapshot.data?.docs ?? [];
        final techMap = <String, String>{};
        for (final doc in techDocs) {
          final data = doc.data()! as Map<String, dynamic>;
          techMap[doc.id] = data['name'] as String? ?? doc.id;
        }

        final myTechId = _resolveMyTechId(techDocs);

        return StreamBuilder<QuerySnapshot>(
          stream: db.collection('repairs').snapshots(),
          builder: (context, repairSnapshot) {
            if (repairSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: LogoLoader());
            }

            final allRepairs = (repairSnapshot.data?.docs ?? []).where((doc) {
              if (myTechId == null) return false;
              final data = doc.data()! as Map<String, dynamic>;
              return (data['technicianId'] as String? ?? '') == myTechId;
            }).toList();

            final pendingRepairs = allRepairs.where((doc) {
              final data = doc.data()! as Map<String, dynamic>;
              return (data['status'] as String? ?? '') == 'Pending';
            }).toList();

            final inProgressRepairs = allRepairs.where((doc) {
              final data = doc.data()! as Map<String, dynamic>;
              return (data['status'] as String? ?? '') == 'In progress';
            }).toList();

            final fixedRepairs = allRepairs.where((doc) {
              final data = doc.data()! as Map<String, dynamic>;
              return (data['status'] as String? ?? '') == 'Fixed';
            }).toList();

            final assignedTpeCount = allRepairs.length;
            final totalEstimatedHours = allRepairs.fold<int>(0, (total, doc) {
              final data = doc.data()! as Map<String, dynamic>;
              return total + ((data['estimatedTime'] as int?) ?? 0);
            });

            return StreamBuilder<QuerySnapshot>(
              stream: db.collection('tpes').snapshots(),
              builder: (context, tpeSnapshot) {
                if (tpeSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: LogoLoader());
                }

                final allTpes = (tpeSnapshot.data?.docs ?? []).where((doc) {
                  if (myTechId == null) return false;
                  final data = doc.data()! as Map<String, dynamic>;
                  return (data['technicianId'] as String? ?? '') == myTechId;
                }).toList();

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TechBanner(
                        theme: theme,
                        assignedCount: assignedTpeCount,
                        pendingCount: pendingRepairs.length,
                        estimatedHours: totalEstimatedHours,
                      ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _QuickStatChip(
                            label: '$assignedTpeCount TPEs in charge',
                            icon: Icons.point_of_sale_rounded,
                            color: const Color(0xFF3A86FF),
                          ),
                          _QuickStatChip(
                            label: '$totalEstimatedHours hours estimated',
                            icon: Icons.timer_outlined,
                            color: const Color(0xFF00C48C),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _SectionLabel(theme: theme, title: 'My Overview'),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _CountCard(
                              title: 'Pending',
                              value: '${pendingRepairs.length}',
                              icon: Icons.hourglass_top_rounded,
                              color: const Color(0xFFFF3B3B),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CountCard(
                              title: 'In Progress',
                              value: '${inProgressRepairs.length}',
                              icon: Icons.autorenew_rounded,
                              color: const Color(0xFFFF7A00),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CountCard(
                              title: 'Fixed',
                              value: '${fixedRepairs.length}',
                              icon: Icons.check_circle_rounded,
                              color: const Color(0xFF00C48C),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (inProgressRepairs.isNotEmpty) ...[
                        _SectionLabel(theme: theme, title: 'Active Repairs'),
                        const SizedBox(height: 12),
                        ...inProgressRepairs.map(
                          (doc) => _RepairCard(
                            doc: doc,
                            techMap: techMap,
                            theme: theme,
                            statusColor: const Color(0xFFFF7A00),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (pendingRepairs.isNotEmpty) ...[
                        _SectionLabel(
                          theme: theme,
                          title: 'Pending Repairs',
                          titleColor: const Color(0xFFFF3B3B),
                        ),
                        const SizedBox(height: 12),
                        ...pendingRepairs
                            .take(5)
                            .map(
                              (doc) => _RepairCard(
                                doc: doc,
                                techMap: techMap,
                                theme: theme,
                                statusColor: const Color(0xFFFF3B3B),
                              ),
                            ),
                        const SizedBox(height: 16),
                      ],
                      if (fixedRepairs.isNotEmpty) ...[
                        _SectionLabel(
                          theme: theme,
                          title: 'Recently Fixed',
                          titleColor: const Color(0xFF00C48C),
                        ),
                        const SizedBox(height: 12),
                        ...fixedRepairs
                            .take(3)
                            .map(
                              (doc) => _RepairCard(
                                doc: doc,
                                techMap: techMap,
                                theme: theme,
                                statusColor: const Color(0xFF00C48C),
                              ),
                            ),
                        const SizedBox(height: 16),
                      ],
                      if (allTpes.isNotEmpty) ...[
                        _SectionLabel(
                          theme: theme,
                          title: 'My Assigned TPEs',
                          titleColor: const Color(0xFF3A86FF),
                        ),
                        const SizedBox(height: 12),
                        ...allTpes.map((doc) {
                          final data = doc.data()! as Map<String, dynamic>;
                          final status = data['status'] as String? ?? 'Unknown';
                          final statusColor = status == 'Active'
                              ? const Color(0xFF00C48C)
                              : status == 'In repair'
                              ? const Color(0xFFFF7A00)
                              : const Color(0xFFFF3B3B);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(
                                Icons.point_of_sale_rounded,
                                color: statusColor,
                              ),
                              title: Text(
                                doc.id,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(status),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                      if (allRepairs.isEmpty && allTpes.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.build_outlined,
                                  size: 64,
                                  color: theme.colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.3),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  myTechId == null
                                      ? 'No technician profile linked to your account'
                                      : 'No repairs or TPEs assigned yet',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _TechBanner extends StatelessWidget {
  const _TechBanner({
    required this.theme,
    required this.assignedCount,
    required this.pendingCount,
    required this.estimatedHours,
  });

  final ThemeData theme;
  final int assignedCount;
  final int pendingCount;
  final int estimatedHours;

  @override
  Widget build(BuildContext context) {
    final name = RoleService.instance.displayName;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF7A00), Color(0xFFFF9F43)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF7A00).withValues(alpha: 0.3),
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
              const Icon(
                Icons.engineering_rounded,
                color: Colors.white70,
                size: 28,
              ),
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
            'My Repairs · $assignedCount TPEs in charge · ${estimatedHours}h estimated · $pendingCount pending',
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _QuickStatChip extends StatelessWidget {
  const _QuickStatChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.theme,
    required this.title,
    this.titleColor,
  });

  final ThemeData theme;
  final String title;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: titleColor ?? theme.colorScheme.primary,
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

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
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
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

class _RepairCard extends StatelessWidget {
  const _RepairCard({
    required this.doc,
    required this.techMap,
    required this.theme,
    required this.statusColor,
  });

  final QueryDocumentSnapshot doc;
  final Map<String, String> techMap;
  final ThemeData theme;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    final data = doc.data()! as Map<String, dynamic>;
    final tpeId = data['tpeId'] as String? ?? 'Unknown';
    final status = data['status'] as String? ?? '';
    final techId = data['technicianId'] as String? ?? '';
    final techName = techMap[techId] ?? 'Unassigned';
    final notes = data['notes'] as String? ?? '';
    final estimatedTime = data['estimatedTime'] as int? ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showUpdateDialog(context, doc),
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
                    Icons.build_rounded,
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
                        'TPE: $tpeId',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tech: $techName',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (estimatedTime > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          'ETA: ${estimatedTime}h',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (notes.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          notes,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showUpdateDialog(
    BuildContext context,
    QueryDocumentSnapshot repairDoc,
  ) {
    final data = repairDoc.data()! as Map<String, dynamic>;
    final currentStatus = data['status'] as String? ?? 'Pending';
    final notesController = TextEditingController(
      text: data['notes'] as String? ?? '',
    );
    String selectedStatus = currentStatus;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF7A00).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.build_rounded,
                    color: Color(0xFFFF7A00),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('Update Repair'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TPE: ${data['tpeId']}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: selectedStatus,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      prefixIcon: Icon(Icons.flag_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: ['Pending', 'In progress', 'Fixed']
                        .map(
                          (status) => DropdownMenuItem(
                            value: status,
                            child: Text(status),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedStatus = value);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: notesController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Repair Notes',
                      hintText: 'Add details about the repair...',
                      prefixIcon: Icon(Icons.notes_rounded),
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
                onPressed: () async {
                  final updates = <String, dynamic>{
                    'status': selectedStatus,
                    'notes': notesController.text.trim(),
                  };

                  await FirebaseFirestore.instance
                      .collection('repairs')
                      .doc(repairDoc.id)
                      .update(updates);

                  if (selectedStatus == 'Fixed') {
                    final tpeId = data['tpeId'] as String?;
                    if (tpeId != null) {
                      await FirebaseFirestore.instance
                          .collection('tpes')
                          .doc(tpeId)
                          .update({
                            'status': 'Active',
                            'updatedAt': FieldValue.serverTimestamp(),
                          });
                    }
                  }

                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }
}
