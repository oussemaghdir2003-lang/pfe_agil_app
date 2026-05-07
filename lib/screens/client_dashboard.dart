import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/alert_service.dart';
import '../widgets/offline_banner.dart';
import 'agil_assistant_screen.dart';
import 'alerts_screen.dart';
import 'client_home_screen.dart';
import 'community_reports_screen.dart';
import 'favorite_stations_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';

class ClientDashboard extends StatefulWidget {
  const ClientDashboard({super.key});

  @override
  State<ClientDashboard> createState() => _ClientDashboardState();
}

class _ClientDashboardState extends State<ClientDashboard> {
  int _currentIndex = 0;

  static const _titles = ['Home', 'Community', 'Favorites', 'Map', 'Profile'];

  static const _screens = <Widget>[
    ClientHomeScreen(),
    CommunityReportsScreen(),
    FavoriteStationsScreen(),
    MapScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person_rounded,
                color: Color(0xFF9B59B6), size: 22),
            const SizedBox(width: 8),
            Text(
              _titles[_currentIndex],
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AgilAssistantScreen(),
              ),
            ),
            icon: const Icon(Icons.smart_toy_outlined),
            tooltip: 'AGIL Assistant',
          ),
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
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum_rounded),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border_rounded),
            selectedIcon: Icon(Icons.favorite_rounded),
            label: 'Favorites',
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
