import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../models/app_user.dart';
import '../services/alert_service.dart';
import '../widgets/offline_banner.dart';
import '../widgets/route_guard.dart';
import 'alerts_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_dashboard_content.dart';
import 'map_screen.dart';
import 'tpe_list_screen.dart';
import 'repairs_screen.dart';
import 'technicians_screen.dart';
import 'stations_screen.dart';
import 'profile_screen.dart';
import 'user_approval_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _currentIndex = 0;

  static const _titles = [
    'Admin Dashboard',
    'TPE List',
    'Map',
    'Repairs',
    'Management',
  ];

  static const _screens = <Widget>[
    AdminDashboardContent(),
    TpeListScreen(),
    MapScreen(),
    RepairsScreen(),
    _AdminMoreScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.admin_panel_settings_rounded,
                color: Color(0xFFFF7A00), size: 22),
            const SizedBox(width: 8),
            Text(
              _titles[_currentIndex],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3A86FF), Color(0xFF0A1F44)],
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'ADMIN',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          if (firebaseReady)
            StreamBuilder<int>(
              stream: AlertService.instance.unreadCountStream(),
              builder: (context, snap) {
                final count = snap.data ?? 0;
                return IconButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AlertsScreen()),
                  ),
                  icon: Badge(
                    isLabelVisible: count > 0,
                    label: Text('$count'),
                    backgroundColor: const Color(0xFFFF3B3B),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                  tooltip: 'Alerts',
                );
              },
            ),
        ],
      ),
      body: OfflineAwareBanner(
        child: _screens[_currentIndex],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        indicatorColor: theme.colorScheme.primary.withValues(alpha: 0.12),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          const NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: 'TPE List',
          ),
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Map',
          ),
          const NavigationDestination(
            icon: Icon(Icons.build_outlined),
            selectedIcon: Icon(Icons.build),
            label: 'Repairs',
          ),
          NavigationDestination(
            icon: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('isApproved', isEqualTo: false)
                  .snapshots(),
              builder: (context, snap) {
                final count = snap.data?.docs.length ?? 0;
                return Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  backgroundColor: const Color(0xFFFF3B3B),
                  child: const Icon(Icons.settings_outlined),
                );
              },
            ),
            selectedIcon: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('isApproved', isEqualTo: false)
                  .snapshots(),
              builder: (context, snap) {
                final count = snap.data?.docs.length ?? 0;
                return Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  backgroundColor: const Color(0xFFFF3B3B),
                  child: const Icon(Icons.settings),
                );
              },
            ),
            label: 'Manage',
          ),
        ],
      ),
    );
  }
}

// ── Admin "More" screen with full management access ────────────────────
class _AdminMoreScreen extends StatelessWidget {
  const _AdminMoreScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildInfoBanner(theme, 'Management Panel',
            'Manage stations, technicians & settings',
            Icons.admin_panel_settings_rounded, const Color(0xFF3A86FF)),
        const SizedBox(height: 16),
        _MoreTile(
          icon: Icons.local_gas_station_rounded,
          title: 'Stations',
          subtitle: 'Manage all stations',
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
        const SizedBox(height: 8),
        _MoreTile(
          icon: Icons.engineering_rounded,
          title: 'Technicians',
          subtitle: 'Manage technician list',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RouteGuard(
                allowedRoles: const [UserRole.admin],
                child: Scaffold(
                  appBar: AppBar(title: const Text('Technicians')),
                  body: const TechniciansScreen(),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _MoreTile(
          icon: Icons.how_to_reg_rounded,
          title: 'User Approvals',
          subtitle: 'Approve pending registrations',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RouteGuard(
                allowedRoles: const [UserRole.admin],
                child: Scaffold(
                  appBar: AppBar(title: const Text('User Approvals')),
                  body: const UserApprovalScreen(),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _MoreTile(
          icon: Icons.forum_rounded,
          title: 'Client Reports',
          subtitle: 'Moderate and hide reports',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Client Reports')),
                body: const AdminReportsScreen(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _MoreTile(
          icon: Icons.person,
          title: 'Profile',
          subtitle: 'Account & logout',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Profile')),
                body: const ProfileScreen(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static Widget _buildInfoBanner(ThemeData theme, String role, String desc,
      IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, color.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 32),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(role,
                    style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w800)),
                Text(desc,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: Colors.white70)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Shared tile widget ─────────────────────────────────────────────────
class _MoreTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MoreTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: theme.colorScheme.primary, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        )),
                  ],
                ),
              ),
              Icon(Icons.chevron_right,
                  color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
