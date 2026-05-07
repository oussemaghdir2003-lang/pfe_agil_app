import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/alert_service.dart';
import '../widgets/offline_banner.dart';
import 'alerts_screen.dart';
import 'nearest_stations_screen.dart';
import 'station_dashboard_content.dart';
import 'tpe_list_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';

class StationDashboard extends StatefulWidget {
  const StationDashboard({super.key});

  @override
  State<StationDashboard> createState() => _StationDashboardState();
}

class _StationDashboardState extends State<StationDashboard> {
  int _currentIndex = 0;

  static const _titles = [
    'Station Overview',
    'Nearest Stations',
    'TPE List',
    'Map',
    'Profile',
  ];

  static const _screens = <Widget>[
    StationDashboardContent(),
    NearestStationsScreen(),
    TpeListScreen(),
    MapScreen(),
    _StationProfileWrapper(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.store_rounded,
                color: Color(0xFFFF7A00), size: 22),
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
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.near_me_outlined),
            selectedIcon: Icon(Icons.near_me),
            label: 'Nearby',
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
            icon: Icon(Icons.person_outlined),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _StationProfileWrapper extends StatelessWidget {
  const _StationProfileWrapper();

  @override
  Widget build(BuildContext context) {
    return const ProfileScreen();
  }
}
