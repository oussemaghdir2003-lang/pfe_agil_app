import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/station_scorer.dart';
import 'agil_assistant_screen.dart';
import 'community_reports_screen.dart';
import 'favorite_stations_screen.dart';
import 'nearest_stations_screen.dart';
import 'qr_scanner_screen.dart';
import 'report_issue_screen.dart';

class ClientHomeScreen extends StatefulWidget {
  const ClientHomeScreen({super.key});

  @override
  State<ClientHomeScreen> createState() => _ClientHomeScreenState();
}

class _ClientHomeScreenState extends State<ClientHomeScreen> {
  ScoredStation? _nearest;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadNearest();
  }

  Future<void> _loadNearest() async {
    setState(() => _loading = true);
    try {
      final pos = await _getPosition();
      if (pos == null) {
        setState(() => _loading = false);
        return;
      }
      final scored = await StationScorer.score(
        userLat: pos.latitude,
        userLng: pos.longitude,
      );
      if (mounted) {
        setState(() {
          _nearest = scored.isNotEmpty ? scored.first : null;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Position?> _getPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) return null;
      }
      if (perm == LocationPermission.deniedForever) return null;
      return Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadNearest,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          // ── Greeting ──────────────────────────────────────
          const Text(
            'Welcome',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0A1F44),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'What would you like to do?',
            style: TextStyle(fontSize: 15, color: Colors.grey),
          ),
          const SizedBox(height: 28),

          // ── Quick info card ────────────────────────────────
          _NearestInfoCard(
            station: _nearest,
            loading: _loading,
          ),
          const SizedBox(height: 28),

          // ── Action buttons ─────────────────────────────────
          _ActionTile(
            icon: Icons.smart_toy_rounded,
            label: 'AGIL Assistant',
            subtitle: 'Chat for help and quick actions',
            color: const Color(0xFF3A86FF),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AgilAssistantScreen(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _ActionTile(
            icon: Icons.qr_code_scanner_rounded,
            label: 'Scan QR',
            subtitle: 'Scan a TPE QR code',
            color: const Color(0xFF00A6A6),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const QrScannerScreen()),
            ),
          ),
          const SizedBox(height: 14),
          _ActionTile(
            icon: Icons.near_me_rounded,
            label: 'Find Nearest Station',
            subtitle: 'Stations with available TPE',
            color: const Color(0xFF00C48C),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const NearestStationsScreen()),
            ),
          ),
          const SizedBox(height: 14),
          _ActionTile(
            icon: Icons.report_problem_rounded,
            label: 'Report a Problem',
            subtitle: 'Report a TPE or station problem',
            color: const Color(0xFFFF7A00),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const ReportIssueScreen()),
            ),
          ),
          const SizedBox(height: 14),
          _ActionTile(
            icon: Icons.forum_rounded,
            label: 'Community Reports',
            subtitle: 'See reports from other clients',
            color: const Color(0xFF6C63FF),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CommunityReportsScreen(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _ActionTile(
            icon: Icons.favorite_rounded,
            label: 'My Favorites',
            subtitle: 'Saved stations quick access',
            color: const Color(0xFFFF3B3B),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const FavoriteStationsScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Nearest station quick info ──────────────────────────────────────────

class _NearestInfoCard extends StatelessWidget {
  const _NearestInfoCard({required this.station, required this.loading});

  final ScoredStation? station;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A1F44), Color(0xFF1A3A6B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A1F44).withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: loading
          ? const Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white54),
                ),
                SizedBox(width: 12),
                Text('Finding nearest station…',
                    style: TextStyle(color: Colors.white60, fontSize: 14)),
              ],
            )
          : station == null
              ? const Row(
                  children: [
                    Icon(Icons.location_off_rounded,
                        color: Colors.white38, size: 20),
                    SizedBox(width: 10),
                    Text('No station data available',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 14)),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded,
                            color: Color(0xFFFF7A00), size: 18),
                        const SizedBox(width: 8),
                        const Text(
                          'Nearest Station',
                          style: TextStyle(
                            color: Color(0xFFFF7A00),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: station!.activeCount > 0
                                ? const Color(0xFF00C48C)
                                    .withValues(alpha: 0.2)
                                : const Color(0xFFFF3B3B)
                                    .withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            station!.activeCount > 0
                                ? 'Available'
                                : 'Unavailable',
                            style: TextStyle(
                              color: station!.activeCount > 0
                                  ? const Color(0xFF00C48C)
                                  : const Color(0xFFFF3B3B),
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      station!.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.location_on_rounded,
                            color: Colors.white38, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          station!.location,
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 13),
                        ),
                        const SizedBox(width: 16),
                        const Icon(Icons.directions_walk_rounded,
                            color: Colors.white38, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          station!.distanceKm < 1
                              ? '${(station!.distanceKm * 1000).round()} m'
                              : '${station!.distanceKm.toStringAsFixed(1)} km',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 13),
                        ),
                        const SizedBox(width: 16),
                        const Icon(Icons.check_circle_rounded,
                            color: Colors.white38, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '${station!.activeCount} Active',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 13),
                        ),
                      ],
                    ),
                  ],
                ),
    );
  }
}

// ── Big action tile ─────────────────────────────────────────────────────

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: Color(0xFF0A1F44),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                          color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  color: Colors.grey.shade400, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
