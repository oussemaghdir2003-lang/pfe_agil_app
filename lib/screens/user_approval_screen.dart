import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';

class UserApprovalScreen extends StatelessWidget {
  const UserApprovalScreen({super.key});

  Future<void> _approveUser(AppUser user) async {
    final db = FirebaseFirestore.instance;
    final batch = db.batch();

    batch.update(db.collection('users').doc(user.id), {
      'isApproved': true,
      'idCardReviewedAt': FieldValue.serverTimestamp(),
    });

    if (user.role == UserRole.technician) {
      batch.set(db.collection('technicians').doc(user.id), {
        'name': user.name,
        'email': user.email,
        'userId': user.id,
      }, SetOptions(merge: true));
    }

    await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('isApproved', isEqualTo: false)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 64,
                  color: Colors.green.shade300,
                ),
                const SizedBox(height: 16),
                Text(
                  'No pending approvals',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data()! as Map<String, dynamic>;
            final user = AppUser.fromMap(doc.id, data);

            return _UserApprovalCard(
              user: user,
              canApprove: !user.requiresIdCard || user.hasSubmittedIdCard,
              onApprove: () async {
                await _approveUser(user);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          user.role == UserRole.technician
                              ? '${user.name} approved and added to technicians'
                              : '${user.name} has been approved and can now log in',
                        ),
                      ],
                    ),
                    backgroundColor: const Color(0xFF00C48C),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              onReject: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Reject User'),
                    content: Text(
                      'Delete ${user.name}\'s account? This cannot be undone.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        child: const Text('Reject'),
                      ),
                    ],
                  ),
                );
                if (confirm != true) return;
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(doc.id)
                    .delete();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${user.name} rejected')),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _UserApprovalCard extends StatelessWidget {
  final AppUser user;
  final bool canApprove;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _UserApprovalCard({
    required this.user,
    required this.canApprove,
    required this.onApprove,
    required this.onReject,
  });

  String _roleName(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.technician:
        return 'Technician';
      case UserRole.station_chef:
        return 'Station Chef';
      case UserRole.client:
        return 'Client';
    }
  }

  Color _roleColor(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return const Color(0xFF3A86FF);
      case UserRole.technician:
        return const Color(0xFFFF7A00);
      case UserRole.station_chef:
        return const Color(0xFF00C48C);
      case UserRole.client:
        return const Color(0xFF9B59B6);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _roleColor(user.role);
    final idCardBytes = user.idCardImageBytes;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.12),
                  child: Text(
                    user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                    style: TextStyle(color: color, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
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
                    _roleName(user.role),
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (user.requiresIdCard) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: canApprove
                      ? const Color(0xFFEAF7FF)
                      : const Color(0xFFFFF3E6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color:
                        (canApprove
                                ? const Color(0xFF3A86FF)
                                : const Color(0xFFFF7A00))
                            .withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      canApprove
                          ? Icons.verified_user_outlined
                          : Icons.warning_amber_rounded,
                      color: canApprove
                          ? const Color(0xFF3A86FF)
                          : const Color(0xFFFF7A00),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        canApprove
                            ? 'National identity card submitted. Review the photo before approving this technician.'
                            : 'This technician cannot be approved yet. They must upload a national identity card photo first.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (idCardBytes != null) ...[
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () {
                    showDialog<void>(
                      context: context,
                      builder: (ctx) => Dialog(
                        child: InteractiveViewer(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              idCardBytes,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      constraints: const BoxConstraints(maxHeight: 220),
                      width: double.infinity,
                      color: Colors.grey.shade100,
                      child: Image.memory(idCardBytes, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ],
              if (user.idCardSubmittedAt != null) ...[
                const SizedBox(height: 8),
                Text(
                  'ID submitted on ${user.idCardSubmittedAt!.day.toString().padLeft(2, '0')}/${user.idCardSubmittedAt!.month.toString().padLeft(2, '0')}/${user.idCardSubmittedAt!.year}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onReject,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: canApprove ? onApprove : null,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(canApprove ? 'Approve' : 'Await ID'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF00C48C),
                      disabledBackgroundColor: Colors.grey.shade300,
                    ),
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
