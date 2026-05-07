import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart' show firebaseReady;
import '../widgets/logo_loader.dart';

// Tunisia center
const _tunisiaCenter = LatLng(35.8, 10.18);

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  String? _selectedStationId;
  Position? _userPosition;

  @override
  void initState() {
    super.initState();
    _loadUserLocation();
  }

  Future<void> _loadUserLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) return;
      }
      if (perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (mounted) setState(() => _userPosition = pos);
    } catch (_) {
      // Map still works without location
    }
  }

  Future<void> _openDirections(double destLat, double destLng) async {
    final origin = _userPosition != null
        ? '${_userPosition!.latitude},${_userPosition!.longitude}'
        : '';
    final dest = '$destLat,$destLng';
    // Google Maps directions URL — works on web, Android, iOS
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

  Future<void> _focusStation(String stationId, _StationInfo info) async {
    setState(() => _selectedStationId = stationId);
    final controller = await _controller.future;
    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: LatLng(info.latitude, info.longitude), zoom: 14),
      ),
    );
  }

  // ── Haversine distance ─────────────────────────────────────────────
  static double _haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const R = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) *
            cos(_deg2rad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  static double _deg2rad(double deg) => deg * (pi / 180);

  // ── Determine marker hue from TPE statuses ─────────────────────────
  static double _markerHue(List<String> statuses) {
    if (statuses.isEmpty) return BitmapDescriptor.hueYellow;
    final allActive = statuses.every((s) => s == 'Active');
    final allOffline = statuses.every((s) => s == 'Out of service');
    final hasInRepair = statuses.contains('In repair');

    if (allActive) return BitmapDescriptor.hueGreen;
    if (allOffline) return BitmapDescriptor.hueRed;
    if (hasInRepair) return BitmapDescriptor.hueOrange;
    return BitmapDescriptor.hueYellow;
  }

  static Color _statusChipColor(double hue) {
    if (hue == BitmapDescriptor.hueGreen) return const Color(0xFF00C48C);
    if (hue == BitmapDescriptor.hueOrange) return const Color(0xFFFF7A00);
    if (hue == BitmapDescriptor.hueRed) return const Color(0xFFFF3B3B);
    return Colors.grey;
  }

  static String _statusLabel(double hue) {
    if (hue == BitmapDescriptor.hueGreen) return 'All Active';
    if (hue == BitmapDescriptor.hueOrange) return 'Some In Repair';
    if (hue == BitmapDescriptor.hueRed) return 'All Offline';
    return 'Unknown';
  }

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(
        child: Text(
          'Firebase not configured.\nConnect Firebase to see stations on map.',
          textAlign: TextAlign.center,
        ),
      );
    }

    final theme = Theme.of(context);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('stations').snapshots(),
      builder: (context, stationSnap) {
        if (stationSnap.connectionState == ConnectionState.waiting) {
          return const Center(child: LogoLoader());
        }

        final stationDocs = stationSnap.data?.docs ?? [];

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('tpes').snapshots(),
          builder: (context, tpeSnap) {
            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('incidents')
                  .snapshots(),
              builder: (context, incidentSnap) {
                final tpeDocs = tpeSnap.data?.docs ?? [];
                final incidentDocs = incidentSnap.data?.docs ?? [];

                // Group TPEs by station
                final stationTpes = <String, List<Map<String, dynamic>>>{};
                for (final doc in tpeDocs) {
                  final data = doc.data()! as Map<String, dynamic>;
                  final stationId = data['stationId'] as String? ?? '';
                  stationTpes.putIfAbsent(stationId, () => []);
                  stationTpes[stationId]!.add({...data, 'id': doc.id});
                }

                // Build markers
                final markers = <Marker>{};
                final stationInfoMap = <String, _StationInfo>{};

                for (final doc in stationDocs) {
                  final data = doc.data()! as Map<String, dynamic>;
                  final lat = (data['latitude'] as num?)?.toDouble() ?? 0;
                  final lng = (data['longitude'] as num?)?.toDouble() ?? 0;
                  if (lat == 0 && lng == 0) continue;

                  final name = data['name'] as String? ?? 'Unknown';
                  final location = data['location'] as String? ?? '';
                  final tpes = stationTpes[doc.id] ?? [];
                  final statuses = tpes
                      .map((t) => t['status'] as String)
                      .toList();
                  final hue = _markerHue(statuses);

                  final active = statuses.where((s) => s == 'Active').length;
                  final offline = statuses
                      .where((s) => s == 'Out of service')
                      .length;
                  final inRepair = statuses
                      .where((s) => s == 'In repair')
                      .length;

                  stationInfoMap[doc.id] = _StationInfo(
                    name: name,
                    location: location,
                    tpes: tpes,
                    hue: hue,
                    latitude: lat,
                    longitude: lng,
                  );

                  markers.add(
                    Marker(
                      markerId: MarkerId(doc.id),
                      position: LatLng(lat, lng),
                      icon: BitmapDescriptor.defaultMarkerWithHue(hue),
                      infoWindow: InfoWindow(
                        title: name,
                        snippet:
                            'Active: $active · Offline: $offline · Repair: $inRepair',
                      ),
                      onTap: () {
                        setState(() => _selectedStationId = doc.id);
                      },
                    ),
                  );
                }

                // ── Smart suggestion: find best station ──────────
                String? bestStationId;
                String bestStationName = '';
                double bestStationDist = 0;
                String? nearestStationId;
                String nearestStationName = '';
                double nearestStationDist = double.infinity;

                if (_userPosition != null) {
                  // Map tpeId → stationId
                  final tpeToStation = <String, String>{};
                  for (final doc in tpeDocs) {
                    final data = doc.data()! as Map<String, dynamic>;
                    final sid = data['stationId'] as String? ?? '';
                    if (sid.isNotEmpty) tpeToStation[doc.id] = sid;
                  }

                  // Count recent incidents per station (30 days)
                  final cutoff = DateTime.now().subtract(
                    const Duration(days: 30),
                  );
                  final stationIncidents = <String, int>{};
                  for (final doc in incidentDocs) {
                    final data = doc.data()! as Map<String, dynamic>;
                    final tpeId = data['tpeId'] as String? ?? '';
                    final sid = tpeToStation[tpeId];
                    if (sid == null) continue;
                    final date = (data['date'] as Timestamp?)?.toDate();
                    if (date != null && date.isBefore(cutoff)) continue;
                    stationIncidents[sid] = (stationIncidents[sid] ?? 0) + 1;
                  }

                  // Score stations (only those with active TPEs)
                  double maxDist = 0;
                  int maxInc = 1;
                  final candidates = <_ScoredEntry>[];

                  for (final entry in stationInfoMap.entries) {
                    final info = entry.value;
                    final dist = _haversineKm(
                      _userPosition!.latitude,
                      _userPosition!.longitude,
                      info.latitude,
                      info.longitude,
                    );

                    if (dist < nearestStationDist) {
                      nearestStationDist = dist;
                      nearestStationId = entry.key;
                      nearestStationName = info.name;
                    }

                    final activeCount = info.tpes
                        .where((t) => t['status'] == 'Active')
                        .length;
                    if (activeCount == 0) continue;
                    final inc = stationIncidents[entry.key] ?? 0;
                    if (dist > maxDist) maxDist = dist;
                    if (inc > maxInc) maxInc = inc;

                    candidates.add(
                      _ScoredEntry(
                        id: entry.key,
                        name: info.name,
                        dist: dist,
                        activeRatio: activeCount / info.tpes.length,
                        incidents: inc,
                      ),
                    );
                  }

                  if (candidates.isNotEmpty && maxDist > 0) {
                    double bestScore = double.infinity;
                    for (final c in candidates) {
                      final s =
                          0.40 * (c.dist / maxDist) +
                          0.35 * (1.0 - c.activeRatio) +
                          0.25 * (c.incidents / maxInc);
                      if (s < bestScore) {
                        bestScore = s;
                        bestStationId = c.id;
                        bestStationName = c.name;
                        bestStationDist = c.dist;
                      }
                    }

                    // Replace best station marker with highlighted one
                    if (bestStationId != null) {
                      markers.removeWhere(
                        (m) => m.markerId.value == bestStationId,
                      );
                      final bestInfo = stationInfoMap[bestStationId]!;
                      final bestActive = bestInfo.tpes
                          .where((t) => t['status'] == 'Active')
                          .length;
                      markers.add(
                        Marker(
                          markerId: MarkerId(bestStationId),
                          position: LatLng(
                            bestInfo.latitude,
                            bestInfo.longitude,
                          ),
                          icon: BitmapDescriptor.defaultMarkerWithHue(
                            BitmapDescriptor.hueViolet,
                          ),
                          infoWindow: InfoWindow(
                            title: '⭐ ${bestInfo.name} (Best)',
                            snippet:
                                'Active: $bestActive · ${bestStationDist.toStringAsFixed(1)} km',
                          ),
                          zIndexInt: 3,
                          onTap: () {
                            setState(() => _selectedStationId = bestStationId);
                          },
                        ),
                      );
                    }
                  }
                }

                final selectedInfo = _selectedStationId != null
                    ? stationInfoMap[_selectedStationId]
                    : null;

                return Stack(
                  children: [
                    // ── Google Map ──────────────────────────────────
                    GoogleMap(
                      initialCameraPosition: const CameraPosition(
                        target: _tunisiaCenter,
                        zoom: 7,
                      ),
                      markers: markers,
                      onMapCreated: (controller) {
                        if (!_controller.isCompleted) {
                          _controller.complete(controller);
                        }
                      },
                      onTap: (_) => setState(() => _selectedStationId = null),
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      mapToolbarEnabled: false,
                    ),

                    // ── Legend chips ─────────────────────────────────
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: SafeArea(
                        child: Row(
                          children: [
                            _LegendChip(
                              color: const Color(0xFF00C48C),
                              label: 'Active',
                            ),
                            const SizedBox(width: 6),
                            _LegendChip(
                              color: const Color(0xFFFF7A00),
                              label: 'Repair',
                            ),
                            const SizedBox(width: 6),
                            _LegendChip(
                              color: const Color(0xFFFF3B3B),
                              label: 'Offline',
                            ),
                            if (bestStationId != null) ...[
                              const SizedBox(width: 6),
                              _LegendChip(
                                color: const Color(0xFF9B59B6),
                                label: 'Best',
                              ),
                            ],
                            const Spacer(),
                            // Zoom controls
                            Material(
                              elevation: 2,
                              borderRadius: BorderRadius.circular(12),
                              color: Colors.white,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _ZoomButton(
                                    icon: Icons.add_rounded,
                                    onTap: () async {
                                      final c = await _controller.future;
                                      c.animateCamera(CameraUpdate.zoomIn());
                                    },
                                    isTop: true,
                                  ),
                                  Container(
                                    height: 1,
                                    width: 36,
                                    color: Colors.grey.shade200,
                                  ),
                                  _ZoomButton(
                                    icon: Icons.remove_rounded,
                                    onTap: () async {
                                      final c = await _controller.future;
                                      c.animateCamera(CameraUpdate.zoomOut());
                                    },
                                    isTop: false,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── Best station suggestion banner ──────────
                    if (bestStationId != null)
                      Positioned(
                        bottom: selectedInfo != null ? 280 : 70,
                        left: 12,
                        right: 60,
                        child: GestureDetector(
                          onTap: () => _focusStation(
                            bestStationId!,
                            stationInfoMap[bestStationId]!,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0A1F44), Color(0xFF1A3A6B)],
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF3A86FF,
                                  ).withValues(alpha: 0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.auto_awesome_rounded,
                                  color: Color(0xFFFF7A00),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Best option for you',
                                        style: TextStyle(
                                          color: Color(0xFFFF7A00),
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11,
                                        ),
                                      ),
                                      Text(
                                        '$bestStationName · ${bestStationDist.toStringAsFixed(1)} km',
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.9,
                                          ),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white54,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    // ── Fit all markers button ─────────────────────
                    if (nearestStationId != null)
                      Positioned(
                        bottom: selectedInfo != null ? 266 : 72,
                        right: 12,
                        child: FloatingActionButton.small(
                          heroTag: 'nearestStation',
                          backgroundColor: const Color(0xFF3A86FF),
                          foregroundColor: Colors.white,
                          tooltip:
                              'Nearest station: $nearestStationName (${nearestStationDist.toStringAsFixed(1)} km)',
                          onPressed: () => _focusStation(
                            nearestStationId!,
                            stationInfoMap[nearestStationId]!,
                          ),
                          child: const Icon(Icons.near_me_rounded),
                        ),
                      ),
                    Positioned(
                      bottom: selectedInfo != null ? 210 : 16,
                      right: 12,
                      child: FloatingActionButton.small(
                        heroTag: 'fitAll',
                        backgroundColor: Colors.white,
                        onPressed: () async {
                          if (markers.isEmpty) return;
                          final c = await _controller.future;
                          final bounds = _boundsFromMarkers(markers);
                          c.animateCamera(
                            CameraUpdate.newLatLngBounds(bounds, 60),
                          );
                        },
                        child: Icon(
                          Icons.fit_screen_rounded,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),

                    // ── Bottom info card ────────────────────────────
                    if (selectedInfo != null)
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: _StationInfoCard(
                          info: selectedInfo,
                          isBest: _selectedStationId == bestStationId,
                          onClose: () =>
                              setState(() => _selectedStationId = null),
                          onGetDirections: () => _openDirections(
                            selectedInfo.latitude,
                            selectedInfo.longitude,
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  static LatLngBounds _boundsFromMarkers(Set<Marker> markers) {
    double minLat = 90, maxLat = -90, minLng = 180, maxLng = -180;
    for (final m in markers) {
      if (m.position.latitude < minLat) minLat = m.position.latitude;
      if (m.position.latitude > maxLat) maxLat = m.position.latitude;
      if (m.position.longitude < minLng) minLng = m.position.longitude;
      if (m.position.longitude > maxLng) maxLng = m.position.longitude;
    }
    return LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
  }
}

// ── Data holder ─────────────────────────────────────────────────────────
class _StationInfo {
  final String name;
  final String location;
  final List<Map<String, dynamic>> tpes;
  final double hue;
  final double latitude;
  final double longitude;

  const _StationInfo({
    required this.name,
    required this.location,
    required this.tpes,
    required this.hue,
    required this.latitude,
    required this.longitude,
  });
}

// ── Bottom sheet info card ──────────────────────────────────────────────
class _StationInfoCard extends StatelessWidget {
  final _StationInfo info;
  final bool isBest;
  final VoidCallback onClose;
  final VoidCallback onGetDirections;

  const _StationInfoCard({
    required this.info,
    this.isBest = false,
    required this.onClose,
    required this.onGetDirections,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = info.tpes.where((t) => t['status'] == 'Active').length;
    final inRepair = info.tpes.where((t) => t['status'] == 'In repair').length;
    final outOfService = info.tpes
        .where((t) => t['status'] == 'Out of service')
        .length;
    final hueColor = _MapScreenState._statusChipColor(info.hue);
    final hueLabel = _MapScreenState._statusLabel(info.hue);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          // Best option badge
          if (isBest)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A1F44), Color(0xFF1A3A6B)],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFFFF7A00),
                    size: 16,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Best option for you',
                    style: TextStyle(
                      color: Color(0xFFFF7A00),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          // Header row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: hueColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.local_gas_station_rounded,
                  color: hueColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (info.location.isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_rounded,
                            size: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            info.location,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              // Status pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: hueColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: hueColor.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: hueColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      hueLabel,
                      style: TextStyle(
                        color: hueColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, size: 20),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 16),
          // TPE summary row
          Row(
            children: [
              _SummaryTile(
                label: 'Total TPEs',
                value: '${info.tpes.length}',
                color: const Color(0xFF3A86FF),
              ),
              const SizedBox(width: 10),
              _SummaryTile(
                label: 'Active',
                value: '$active',
                color: const Color(0xFF00C48C),
              ),
              const SizedBox(width: 10),
              _SummaryTile(
                label: 'In Repair',
                value: '$inRepair',
                color: const Color(0xFFFF7A00),
              ),
              const SizedBox(width: 10),
              _SummaryTile(
                label: 'Out of Svc',
                value: '$outOfService',
                color: const Color(0xFFFF3B3B),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Get Directions button
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onGetDirections,
              icon: const Icon(Icons.directions_rounded, size: 20),
              label: const Text(
                'Get Directions',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF3A86FF),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Summary tile inside info card ───────────────────────────────────────
class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 18,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Legend chip ──────────────────────────────────────────────────────────
class _LegendChip extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendChip({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Zoom button ─────────────────────────────────────────────────────────
class _ZoomButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isTop;

  const _ZoomButton({
    required this.icon,
    required this.onTap,
    required this.isTop,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.vertical(
        top: isTop ? const Radius.circular(12) : Radius.zero,
        bottom: isTop ? Radius.zero : const Radius.circular(12),
      ),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Icon(icon, size: 20, color: Colors.grey.shade700),
      ),
    );
  }
}

// ── Scored entry for best-station calculation ───────────────────────────
class _ScoredEntry {
  final String id;
  final String name;
  final double dist;
  final double activeRatio;
  final int incidents;

  _ScoredEntry({
    required this.id,
    required this.name,
    required this.dist,
    required this.activeRatio,
    required this.incidents,
  });
}
