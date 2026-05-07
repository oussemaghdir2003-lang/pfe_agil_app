import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../widgets/logo_loader.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(
        child: Text('Firebase not configured.\nConnect Firebase to see live data.',
            textAlign: TextAlign.center),
      );
    }

    final theme = Theme.of(context);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('tpes').snapshots(),
      builder: (context, tpeSnap) {
        if (tpeSnap.connectionState == ConnectionState.waiting) {
          return const Center(child: LogoLoader());
        }

        final tpeDocs = tpeSnap.data?.docs ?? [];
        final total = tpeDocs.length;
        final active = tpeDocs.where((d) => d['status'] == 'Active').length;
        final inRepair = tpeDocs.where((d) => d['status'] == 'In repair').length;
        final outOfService =
            tpeDocs.where((d) => d['status'] == 'Out of service').length;

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('repairs').snapshots(),
          builder: (context, repairSnap) {
            final repairDocs = repairSnap.data?.docs ?? [];
            final pendingRepairs =
                repairDocs.where((d) => d['status'] == 'Pending').length;
            final inProgress =
                repairDocs.where((d) => d['status'] == 'In progress').length;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Welcome banner
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          theme.colorScheme.primary,
                          theme.colorScheme.secondary,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.secondary.withValues(alpha: 0.3),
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
                            const Icon(Icons.local_gas_station_rounded,
                                color: Colors.white70, size: 28),
                            const SizedBox(width: 10),
                            Text(
                              'AGIL Dashboard',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$total TPEs across all stations',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Section title
                  Text(
                    'TPE Overview',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // TPE stat cards grid
                  GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 1.35,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _StatCard(
                        title: 'Total TPEs',
                        value: '$total',
                        icon: Icons.point_of_sale_rounded,
                        color: const Color(0xFF3A86FF),
                        bgGradient: const [Color(0xFFEBF2FF), Color(0xFFD6E6FF)],
                      ),
                      _StatCard(
                        title: 'Active',
                        value: '$active',
                        icon: Icons.check_circle_rounded,
                        color: const Color(0xFF00C48C),
                        bgGradient: const [Color(0xFFE6FBF3), Color(0xFFCCF7E8)],
                      ),
                      _StatCard(
                        title: 'In Repair',
                        value: '$inRepair',
                        icon: Icons.build_rounded,
                        color: const Color(0xFFFF7A00),
                        bgGradient: const [Color(0xFFFFF3E6), Color(0xFFFFE4C4)],
                      ),
                      _StatCard(
                        title: 'Out of Service',
                        value: '$outOfService',
                        icon: Icons.cancel_rounded,
                        color: const Color(0xFFFF3B3B),
                        bgGradient: const [Color(0xFFFFEBEB), Color(0xFFFFD4D4)],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Repairs section
                  Text(
                    'Repair Activity',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: _MiniCard(
                          title: 'Pending',
                          value: '$pendingRepairs',
                          icon: Icons.hourglass_top_rounded,
                          color: const Color(0xFFFF3B3B),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _MiniCard(
                          title: 'In Progress',
                          value: '$inProgress',
                          icon: Icons.autorenew_rounded,
                          color: const Color(0xFFFF7A00),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _MiniCard(
                          title: 'Total Repairs',
                          value: '${repairDocs.length}',
                          icon: Icons.handyman_rounded,
                          color: const Color(0xFF3A86FF),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Recent out-of-service TPEs
                  if (outOfService > 0) ...[
                    Text(
                      'Attention Required',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFF3B3B),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...tpeDocs
                        .where((d) => d['status'] == 'Out of service')
                        .take(3)
                        .map((doc) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEBEB),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.warning_amber_rounded,
                                  color: Color(0xFFFF3B3B), size: 22),
                            ),
                            title: Text(doc.id,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14)),
                            subtitle: const Text('Out of service',
                                style: TextStyle(
                                    color: Color(0xFFFF3B3B), fontSize: 12)),
                            trailing: Icon(Icons.chevron_right,
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── Main stat card ─────────────────────────────────────────────────────
class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final List<Color> bgGradient;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.bgGradient,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: bgGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: color,
                        height: 1,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: color.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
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

// ── Mini stat card for repairs row ─────────────────────────────────────
class _MiniCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _MiniCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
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
