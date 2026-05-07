import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../main.dart' show firebaseReady;
import '../models/client_report.dart';
import '../models/station.dart';
import '../services/client_report_service.dart';
import '../services/role_service.dart';
import '../widgets/client_report_card.dart';
import '../widgets/logo_loader.dart';

class CommunityReportsScreen extends StatefulWidget {
  const CommunityReportsScreen({super.key});

  @override
  State<CommunityReportsScreen> createState() => _CommunityReportsScreenState();
}

class _CommunityReportsScreenState extends State<CommunityReportsScreen> {
  final _db = FirebaseFirestore.instance;
  bool _nearbyOnly = false;
  Position? _position;
  bool _loadingPosition = false;

  Future<void> _toggleNearby(bool enabled) async {
    if (!enabled) {
      setState(() => _nearbyOnly = false);
      return;
    }

    setState(() => _loadingPosition = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Location services are disabled.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is required for nearby filtering.');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      if (!mounted) return;
      setState(() {
        _position = position;
        _nearbyOnly = true;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingPosition = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(child: Text('Firebase not configured.'));
    }

    final currentUserId = RoleService.instance.currentUser?.id;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _db.collection('stations').snapshots(),
      builder: (context, stationSnapshot) {
        final stationMap = <String, Station>{
          for (final doc in stationSnapshot.data?.docs ?? [])
            doc.id: Station.fromMap(doc.data(), doc.id),
        };

        return StreamBuilder<List<ClientReport>>(
          stream: ClientReportService.instance.visibleReportsStream(),
          builder: (context, reportSnapshot) {
            if (stationSnapshot.connectionState == ConnectionState.waiting ||
                reportSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: LogoLoader());
            }

            final reports = (reportSnapshot.data ?? const <ClientReport>[])
                .where((report) => report.createdBy != currentUserId)
                .toList();

            final filteredReports = _nearbyOnly && _position != null
                ? reports.where((report) {
                    final station = stationMap[report.stationId];
                    if (station == null ||
                        (station.latitude == 0 && station.longitude == 0)) {
                      return false;
                    }

                    final distanceKm = Geolocator.distanceBetween(
                          _position!.latitude,
                          _position!.longitude,
                          station.latitude,
                          station.longitude,
                        ) /
                        1000;

                    return distanceKm <= 25;
                  }).toList()
                : reports;

            if (filteredReports.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _ReportsFeedHeader(
                    nearbyOnly: _nearbyOnly,
                    loadingPosition: _loadingPosition,
                    onNearbyChanged: _toggleNearby,
                  ),
                  const SizedBox(height: 32),
                  const _EmptyState(),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              itemCount: filteredReports.length + 1,
              separatorBuilder: (_, index) =>
                  index == 0 ? const SizedBox(height: 20) : const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _ReportsFeedHeader(
                    nearbyOnly: _nearbyOnly,
                    loadingPosition: _loadingPosition,
                    onNearbyChanged: _toggleNearby,
                  );
                }

                final report = filteredReports[index - 1];
                final station = stationMap[report.stationId];
                final distanceKm = _position != null &&
                        station != null &&
                        !(station.latitude == 0 && station.longitude == 0)
                    ? Geolocator.distanceBetween(
                          _position!.latitude,
                          _position!.longitude,
                          station.latitude,
                          station.longitude,
                        ) /
                        1000
                    : null;

                return ClientReportCard(
                  report: report,
                  stationName: station?.name ?? 'Unknown station',
                  distanceKm: distanceKm,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ReportsFeedHeader extends StatelessWidget {
  const _ReportsFeedHeader({
    required this.nearbyOnly,
    required this.loadingPosition,
    required this.onNearbyChanged,
  });

  final bool nearbyOnly;
  final bool loadingPosition;
  final ValueChanged<bool> onNearbyChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A1F44), Color(0xFF23477C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Community Reports',
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'See what other clients are reporting in real time.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 18),
          Material(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            child: SwitchListTile(
              value: nearbyOnly,
              onChanged: loadingPosition ? null : onNearbyChanged,
              activeThumbColor: const Color(0xFFFF7A00),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              title: const Text(
                'Nearby stations only',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                loadingPosition
                    ? 'Getting your location...'
                    : 'Limit the feed to reports within 25 km.',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Column(
        children: [
          Icon(
            Icons.forum_outlined,
            size: 56,
            color: theme.colorScheme.outline,
          ),
          const SizedBox(height: 14),
          Text(
            'No reports to show yet',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'When clients submit visible reports, they will appear here.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
