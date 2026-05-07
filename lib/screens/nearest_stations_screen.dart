import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/favorites_service.dart';
import '../services/station_scorer.dart';


/// Shows nearest stations that have at least one active TPE,
/// sorted by distance from the user's current GPS position.
class NearestStationsScreen extends StatefulWidget {
  const NearestStationsScreen({super.key});

  @override
  State<NearestStationsScreen> createState() => _NearestStationsScreenState();
}

class _NearestStationsScreenState extends State<NearestStationsScreen> {
  bool _loading = true;
  String? _error;
  Position? _userPosition;
  List<ScoredStation> _results = [];
  String? _bestStationId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ───────── Data loading ─────────

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // 1. Get user location
      final pos = await _getUserPosition();
      _userPosition = pos;

      // 2. Use smart scorer (distance + availability + incidents)
      final scored = await StationScorer.score(
        userLat: pos.latitude,
        userLng: pos.longitude,
      );

      setState(() {
        _results = scored;
        _bestStationId = scored.isNotEmpty ? scored.first.id : null;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  // ───────── GPS ─────────

  Future<Position> _getUserPosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw 'Location services are disabled. Please enable GPS.';
    }

    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) {
        throw 'Location permission denied.';
      }
    }
    if (perm == LocationPermission.deniedForever) {
      throw 'Location permission permanently denied. Enable it in Settings.';
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
  }

  // ───────── Haversine formula ─────────

  static double _haversineKm(
      double lat1, double lon1, double lat2, double lon2) {
    const R = 6371.0; // Earth radius in km
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) * cos(_deg2rad(lat2)) *
        sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  static double _deg2rad(double deg) => deg * (pi / 180);

  Future<void> _openDirectionsFor(ScoredStation station) async {
    final origin = _userPosition != null
        ? '${_userPosition!.latitude},${_userPosition!.longitude}'
        : '';
    final dest = '${station.latitude},${station.longitude}';
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '${origin.isNotEmpty ? '&origin=$origin' : ''}'
      '&destination=$dest'
      '&travelmode=driving',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  // ───────── UI ─────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearest Stations',
            style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Getting your location…',
                style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_off_rounded,
                  size: 64, color: Color(0xFFFF3B3B)),
              const SizedBox(height: 16),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_results.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No stations with active TPE found',
                style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Best station suggestion
        if (_bestStationId != null)
          _BestStationBanner(
            station: _results.first,
            onTap: () => _openDirectionsFor(_results.first),
          ),

        // Location header
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0A1F44), Color(0xFF1A3A6B)],
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.my_location_rounded,
                  color: Color(0xFF3A86FF), size: 20),
              const SizedBox(width: 8),
              Text(
                'Your location: ${_userPosition!.latitude.toStringAsFixed(4)}, '
                '${_userPosition!.longitude.toStringAsFixed(4)}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const Spacer(),
              Text(
                '${_results.length} station${_results.length == 1 ? '' : 's'}',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),

        // Station list
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: _results.length,
              itemBuilder: (context, index) {
                final item = _results[index];
                return _StationCard(
                  item: item,
                  rank: index + 1,
                  isBest: item.id == _bestStationId,
                  userPosition: _userPosition,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

// ───────── Best station banner ─────────

class _BestStationBanner extends StatelessWidget {
  const _BestStationBanner({required this.station, required this.onTap});

  final ScoredStation station;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final distText = station.distanceKm < 1
        ? '${(station.distanceKm * 1000).round()} m'
        : '${station.distanceKm.toStringAsFixed(1)} km';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0A1F44), Color(0xFF1A3A6B)],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF3A86FF).withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFF7A00).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.auto_awesome_rounded,
                  color: Color(0xFFFF7A00), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Best option for you',
                    style: TextStyle(
                      color: Color(0xFFFF7A00),
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    station.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _BannerChip(
                          icon: Icons.directions_walk_rounded,
                          label: distText),
                      const SizedBox(width: 8),
                      _BannerChip(
                          icon: Icons.check_circle_rounded,
                          label: '${station.activeCount} Active'),
                      const SizedBox(width: 8),
                      _BannerChip(
                          icon: Icons.warning_amber_rounded,
                          label: '${station.incidentCount} Issues'),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.directions_rounded,
                color: Color(0xFF3A86FF), size: 24),
          ],
        ),
      ),
    );
  }
}

class _BannerChip extends StatelessWidget {
  const _BannerChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: Colors.white54),
        const SizedBox(width: 3),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }
}

// ───────── Station card ─────────

class _StationCard extends StatelessWidget {
  const _StationCard({
    required this.item,
    required this.rank,
    this.isBest = false,
    this.userPosition,
  });

  final ScoredStation item;
  final int rank;
  final bool isBest;
  final Position? userPosition;

  @override
  Widget build(BuildContext context) {
    final distText = item.distanceKm < 1
        ? '${(item.distanceKm * 1000).round()} m'
        : '${item.distanceKm.toStringAsFixed(1)} km';

    // Availability color
    final availRatio = item.activeCount / item.totalCount;
    final Color availColor;
    if (availRatio >= 0.8) {
      availColor = const Color(0xFF00C48C);
    } else if (availRatio >= 0.5) {
      availColor = const Color(0xFFFF7A00);
    } else {
      availColor = const Color(0xFFFF3B3B);
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: isBest ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isBest
            ? const BorderSide(color: Color(0xFFFF7A00), width: 2)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            // Rank badge
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isBest
                    ? const Color(0xFFFF7A00)
                    : rank == 1
                        ? const Color(0xFF3A86FF)
                        : const Color(0xFFE8EDF3),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: isBest
                  ? const Icon(Icons.star_rounded,
                      color: Colors.white, size: 20)
                  : Text(
                      '$rank',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: rank == 1
                            ? Colors.white
                            : const Color(0xFF0A1F44),
                      ),
                    ),
            ),
            const SizedBox(width: 12),

            // Station info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isBest) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF7A00)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'BEST',
                            style: TextStyle(
                              color: Color(0xFFFF7A00),
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.location,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  // TPE status chips
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _StatusChip(
                        label: '${item.activeCount} Active',
                        color: const Color(0xFF00C48C),
                      ),
                      _StatusChip(
                        label:
                            '${item.totalCount - item.activeCount} Unavail',
                        color: const Color(0xFFFF3B3B),
                      ),
                      if (item.incidentCount > 0)
                        _StatusChip(
                          label: '${item.incidentCount} Issues',
                          color: const Color(0xFFFF7A00),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // Distance + actions
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1F44),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.directions_walk_rounded,
                          color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        distText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: availColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => _openDirections(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3A86FF).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.directions_rounded,
                        color: Color(0xFF3A86FF), size: 18),
                  ),
                ),
                const SizedBox(height: 8),
                StreamBuilder<Set<String>>(
                  stream: FavoritesService.instance.favoritesStream,
                  builder: (context, snap) {
                    final isFav = snap.data?.contains(item.id) ?? false;
                    return InkWell(
                      onTap: () => FavoritesService.instance.toggle(item.id),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isFav
                              ? const Color(0xFFFF3B3B).withValues(alpha: 0.1)
                              : Colors.grey.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          isFav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isFav
                              ? const Color(0xFFFF3B3B)
                              : Colors.grey,
                          size: 18,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDirections(BuildContext context) async {
    final origin = userPosition != null
        ? '${userPosition!.latitude},${userPosition!.longitude}'
        : '';
    final dest = '${item.latitude},${item.longitude}';
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '${origin.isNotEmpty ? '&origin=$origin' : ''}'
      '&destination=$dest'
      '&travelmode=driving',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
