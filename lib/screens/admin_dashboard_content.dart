import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../models/app_user.dart';
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';
import '../widgets/route_guard.dart';
import 'tpe_list_screen.dart';
import 'repairs_screen.dart';
import 'technicians_screen.dart';
import 'stations_screen.dart';

class AdminDashboardContent extends StatelessWidget {
  const AdminDashboardContent({super.key});

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(
        child: Text('Firebase not configured.\nConnect Firebase to see live data.',
            textAlign: TextAlign.center),
      );
    }

    final theme = Theme.of(context);
    final db = FirebaseFirestore.instance;

    return StreamBuilder<QuerySnapshot>(
      stream: db.collection('tpes').snapshots(),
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
          stream: db.collection('repairs').snapshots(),
          builder: (context, repairSnap) {
            return StreamBuilder<QuerySnapshot>(
              stream: db.collection('stations').snapshots(),
              builder: (context, stationSnap) {
                return StreamBuilder<QuerySnapshot>(
                  stream: db.collection('technicians').snapshots(),
                  builder: (context, techSnap) {
                    final repairDocs = repairSnap.data?.docs ?? [];
                    final stationDocs = stationSnap.data?.docs ?? [];
                    final techDocs = techSnap.data?.docs ?? [];
                    final pendingRepairs =
                        repairDocs.where((d) => d['status'] == 'Pending').length;
                    final inProgress =
                        repairDocs.where((d) => d['status'] == 'In progress').length;
                    final fixedRepairs =
                        repairDocs.where((d) => d['status'] == 'Fixed').length;

                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Welcome banner ────────────────────────────
                          _GradientBanner(
                            theme: theme,
                            icon: Icons.admin_panel_settings_rounded,
                            title: 'Welcome, ${RoleService.instance.displayName}',
                            subtitle:
                                'Management Panel · $total TPEs · ${stationDocs.length} stations · ${techDocs.length} technicians',
                          ),
                          const SizedBox(height: 24),

                          // ── Analytics ────────────────────────────────
                          _SectionTitle(theme: theme, title: 'System Analytics'),
                          const SizedBox(height: 12),
                          GridView.count(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 1.35,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              _StatCard(
                                title: 'Total TPEs',
                                value: '$total',
                                icon: Icons.point_of_sale_rounded,
                                color: const Color(0xFF3A86FF),
                                bg: const [Color(0xFFEBF2FF), Color(0xFFD6E6FF)],
                              ),
                              _StatCard(
                                title: 'Active',
                                value: '$active',
                                icon: Icons.check_circle_rounded,
                                color: const Color(0xFF00C48C),
                                bg: const [Color(0xFFE6FBF3), Color(0xFFCCF7E8)],
                              ),
                              _StatCard(
                                title: 'In Repair',
                                value: '$inRepair',
                                icon: Icons.build_rounded,
                                color: const Color(0xFFFF7A00),
                                bg: const [Color(0xFFFFF3E6), Color(0xFFFFE4C4)],
                              ),
                              _StatCard(
                                title: 'Out of Service',
                                value: '$outOfService',
                                icon: Icons.cancel_rounded,
                                color: const Color(0xFFFF3B3B),
                                bg: const [Color(0xFFFFEBEB), Color(0xFFFFD4D4)],
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // ── Repair analytics ─────────────────────────
                          _SectionTitle(theme: theme, title: 'Repair Activity'),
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
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MiniCard(
                                  title: 'In Progress',
                                  value: '$inProgress',
                                  icon: Icons.autorenew_rounded,
                                  color: const Color(0xFFFF7A00),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _MiniCard(
                                  title: 'Fixed',
                                  value: '$fixedRepairs',
                                  icon: Icons.check_circle_outline_rounded,
                                  color: const Color(0xFF00C48C),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // ── Quick Actions ────────────────────────────
                          _SectionTitle(theme: theme, title: 'Quick Actions'),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _ActionCard(
                                  theme: theme,
                                  icon: Icons.add_circle_outline_rounded,
                                  label: 'Add TPE',
                                  color: const Color(0xFF3A86FF),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => const TpeListScreen()),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _ActionCard(
                                  theme: theme,
                                  icon: Icons.local_gas_station_rounded,
                                  label: 'Stations',
                                  color: const Color(0xFFFF7A00),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RouteGuard(
                                        allowedRoles: const [UserRole.admin],
                                        child: Scaffold(
                                          appBar: AppBar(title: const Text('Stations')),
                                          body: const StationsScreen(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _ActionCard(
                                  theme: theme,
                                  icon: Icons.engineering_rounded,
                                  label: 'Technicians',
                                  color: const Color(0xFF00C48C),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RouteGuard(
                                        allowedRoles: const [UserRole.admin],
                                        child: Scaffold(
                                          appBar: AppBar(
                                              title: const Text('Technicians')),
                                          body: const TechniciansScreen(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _ActionCard(
                                  theme: theme,
                                  icon: Icons.build_rounded,
                                  label: 'Repairs',
                                  color: const Color(0xFFFF3B3B),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RouteGuard(
                                        allowedRoles: const [UserRole.admin, UserRole.technician],
                                        child: Scaffold(
                                          appBar: AppBar(title: const Text('Repairs')),
                                          body: const RepairsScreen(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          // ── Attention Required ───────────────────────
                          if (outOfService > 0) ...[
                            _SectionTitle(
                              theme: theme,
                              title: 'Attention Required',
                              titleColor: const Color(0xFFFF3B3B),
                            ),
                            const SizedBox(height: 12),
                            ...tpeDocs
                                .where((d) => d['status'] == 'Out of service')
                                .take(5)
                                .map((doc) => _AlertTile(
                                      id: doc.id,
                                      subtitle: 'Out of service',
                                      color: const Color(0xFFFF3B3B),
                                    )),
                          ],

                          // ── Recent stations ──────────────────────────
                          if (stationDocs.isNotEmpty) ...[
                            const SizedBox(height: 24),
                            _SectionTitle(
                                theme: theme, title: 'Stations Overview'),
                            const SizedBox(height: 12),
                            ...stationDocs.take(4).map((doc) {
                              final data =
                                  doc.data()! as Map<String, dynamic>;
                              final stationTpes = tpeDocs
                                  .where((t) =>
                                      (t.data()! as Map<String, dynamic>)['stationId'] ==
                                      doc.id)
                                  .length;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Card(
                                  child: ListTile(
                                    leading: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEBF2FF),
                                        borderRadius:
                                            BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                          Icons.local_gas_station_rounded,
                                          color: Color(0xFF3A86FF),
                                          size: 22),
                                    ),
                                    title: Text(data['name'] ?? doc.id,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14)),
                                    subtitle: Text('$stationTpes TPEs',
                                        style: const TextStyle(fontSize: 12)),
                                    trailing: Text(
                                        data['location'] ?? '',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        )),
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
          },
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
// Shared widgets
// ═══════════════════════════════════════════════════════════════════════

class _GradientBanner extends StatelessWidget {
  final ThemeData theme;
  final IconData icon;
  final String title;
  final String subtitle;

  const _GradientBanner({
    required this.theme,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
              Icon(icon, color: Colors.white70, size: 28),
              const SizedBox(width: 10),
              Text(title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  )),
            ],
          ),
          const SizedBox(height: 8),
          Text(subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white70,
              )),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final ThemeData theme;
  final String title;
  final Color? titleColor;

  const _SectionTitle({required this.theme, required this.title, this.titleColor});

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

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final List<Color> bg;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(colors: bg, begin: Alignment.topLeft, end: Alignment.bottomRight),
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
                Text(value,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: color,
                          height: 1,
                        )),
                const SizedBox(height: 4),
                Text(title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: color.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        )),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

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
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: color,
                    )),
            const SizedBox(height: 2),
            Text(title,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final ThemeData theme;
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.theme,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 8),
            Text(label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  final String id;
  final String subtitle;
  final Color color;

  const _AlertTile({required this.id, required this.subtitle, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.warning_amber_rounded, color: color, size: 22),
          ),
          title: Text(id,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          subtitle: Text(subtitle,
              style: TextStyle(color: color, fontSize: 12)),
          trailing: Icon(Icons.chevron_right,
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
