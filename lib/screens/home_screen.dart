import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../models/app_user.dart';
import '../services/alert_service.dart';
import '../widgets/offline_banner.dart';
import '../widgets/route_guard.dart';
import 'alerts_screen.dart';
import 'dashboard_screen.dart';
import 'map_screen.dart';
import 'tpe_list_screen.dart';
import 'repairs_screen.dart';
import 'technicians_screen.dart';
import 'stations_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  static const _titles = [
    'Dashboard',
    'TPE List',
    'Map',
    'Repairs',
    'More',
  ];

  static const _screens = <Widget>[
    DashboardScreen(),
    TpeListScreen(),
    MapScreen(),
    RepairsScreen(),
    _MoreScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_gas_station_rounded, color: const Color(0xFFFF7A00), size: 22),
            const SizedBox(width: 8),
            Text(
              _titles[_currentIndex],
              style: const TextStyle(fontWeight: FontWeight.w700),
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
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.point_of_sale_outlined),
            selectedIcon: Icon(Icons.point_of_sale),
            label: 'TPE List',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.build_outlined),
            selectedIcon: Icon(Icons.build),
            label: 'Repairs',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}

class _MoreScreen extends StatelessWidget {
  const _MoreScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _MoreTile(
          icon: Icons.local_gas_station_rounded,
          title: 'Stations',
          subtitle: 'Manage station list',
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
}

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
