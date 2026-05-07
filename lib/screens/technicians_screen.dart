import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';

class TechniciansScreen extends StatelessWidget {
  const TechniciansScreen({super.key});

  Map<String, _TechnicianLoad> _buildWorkloadMap(
    List<QueryDocumentSnapshot> repairDocs,
  ) {
    final workload = <String, _TechnicianLoad>{};

    for (final doc in repairDocs) {
      final data = doc.data()! as Map<String, dynamic>;
      final status = data['status'] as String? ?? 'Pending';
      if (status == 'Fixed') continue;

      final technicianId = data['technicianId'] as String? ?? '';
      if (technicianId.isEmpty) continue;

      final current = workload[technicianId] ?? const _TechnicianLoad();
      workload[technicianId] = current.copyWith(
        assignedCount: current.assignedCount + 1,
        estimatedHours:
            current.estimatedHours + ((data['estimatedTime'] as int?) ?? 0),
      );
    }

    return workload;
  }

  // ── Add / Edit dialog ───────────────────────────────────────────────
  void _showTechDialog(
    BuildContext context, {
    String? existingId,
    String? currentName,
    String? currentPhone,
  }) {
    final isEdit = existingId != null;
    final nameController = TextEditingController(text: currentName ?? '');
    final phoneController = TextEditingController(text: currentPhone ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return AlertDialog(
          contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isEdit ? Icons.edit_rounded : Icons.engineering_rounded,
                  color: theme.colorScheme.secondary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdit ? 'Edit Technician' : 'Add Technician',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isEdit
                          ? 'Update technician info'
                          : 'Register a new technician',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                TextFormField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    hintText: 'e.g. Ahmed Ben Ali',
                    prefixIcon: Icon(Icons.person_rounded),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Please enter a name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone (optional)',
                    hintText: 'e.g. +216 XX XXX XXX',
                    prefixIcon: Icon(Icons.phone_rounded),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;

                      final db = FirebaseFirestore.instance;
                      final data = {
                        'name': nameController.text.trim(),
                        'phone': phoneController.text.trim(),
                      };

                      if (isEdit) {
                        await db
                            .collection('technicians')
                            .doc(existingId)
                            .update(data);
                      } else {
                        await db.collection('technicians').add(data);
                      }

                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isEdit
                                ? 'Technician updated'
                                : '"${data['name']}" added',
                          ),
                        ),
                      );
                    },
                    icon: Icon(
                      isEdit ? Icons.save_rounded : Icons.person_add_rounded,
                      size: 18,
                    ),
                    label: Text(isEdit ? 'Save Changes' : 'Add Technician'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  // ── Delete confirmation ─────────────────────────────────────────────
  void _confirmDelete(BuildContext context, String docId, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Technician'),
        content: Text(
          'Are you sure you want to delete "$name"?\nThis action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('technicians')
                  .doc(docId)
                  .delete();
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('"$name" deleted')));
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(
        child: Text(
          'Firebase not configured.\nConnect Firebase to see technicians.',
          textAlign: TextAlign.center,
        ),
      );
    }

    final db = FirebaseFirestore.instance;

    return Scaffold(
      floatingActionButton: RoleService.instance.canManageTechnicians
          ? FloatingActionButton.extended(
              onPressed: () => _showTechDialog(context),
              icon: const Icon(Icons.person_add),
              label: const Text('Add Technician'),
            )
          : null,
      body: StreamBuilder<QuerySnapshot>(
        stream: db.collection('technicians').orderBy('name').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: LogoLoader());
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.engineering_outlined,
                    size: 64,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No technicians yet',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('Tap + to add your first technician'),
                ],
              ),
            );
          }

          return StreamBuilder<QuerySnapshot>(
            stream: db.collection('repairs').snapshots(),
            builder: (context, repairSnapshot) {
              if (repairSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: LogoLoader());
              }

              final workloadMap = _buildWorkloadMap(
                repairSnapshot.data?.docs ?? [],
              );

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                itemCount: docs.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data()! as Map<String, dynamic>;
                  final name = data['name'] as String? ?? '';
                  final phone = data['phone'] as String? ?? '';
                  final email = data['email'] as String? ?? '';
                  final workload =
                      workloadMap[doc.id] ?? const _TechnicianLoad();
                  final isBusy = workload.assignedCount > 0;
                  final statusColor = isBusy
                      ? const Color(0xFFFF7A00)
                      : const Color(0xFF00C48C);

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.engineering,
                              color: Theme.of(context).colorScheme.primary,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(
                                          alpha: 0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        isBusy ? 'Busy' : 'Available',
                                        style: TextStyle(
                                          color: statusColor,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (email.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.email_outlined,
                                        size: 14,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          email,
                                          style: TextStyle(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if (phone.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.phone_outlined,
                                        size: 14,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        phone,
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _TechnicianStatChip(
                                      icon: Icons.point_of_sale_rounded,
                                      label:
                                          '${workload.assignedCount} TPE${workload.assignedCount == 1 ? '' : 's'} in charge',
                                      color: const Color(0xFF3A86FF),
                                    ),
                                    _TechnicianStatChip(
                                      icon: Icons.timer_outlined,
                                      label:
                                          '${workload.estimatedHours}h estimated',
                                      color: const Color(0xFF00C48C),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (RoleService.instance.canManageTechnicians)
                            PopupMenuButton<String>(
                              icon: Icon(
                                Icons.more_vert,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _showTechDialog(
                                    context,
                                    existingId: doc.id,
                                    currentName: name,
                                    currentPhone: phone,
                                  );
                                } else if (action == 'delete') {
                                  _confirmDelete(context, doc.id, name);
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_outlined, size: 20),
                                      SizedBox(width: 8),
                                      Text('Edit'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.delete_outline,
                                        size: 20,
                                        color: Colors.red,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Delete',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _TechnicianLoad {
  const _TechnicianLoad({this.assignedCount = 0, this.estimatedHours = 0});

  final int assignedCount;
  final int estimatedHours;

  _TechnicianLoad copyWith({int? assignedCount, int? estimatedHours}) {
    return _TechnicianLoad(
      assignedCount: assignedCount ?? this.assignedCount,
      estimatedHours: estimatedHours ?? this.estimatedHours,
    );
  }
}

class _TechnicianStatChip extends StatelessWidget {
  const _TechnicianStatChip({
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
