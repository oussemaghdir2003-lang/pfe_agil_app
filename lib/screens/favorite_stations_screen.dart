import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/favorites_service.dart';

class FavoriteStationsScreen extends StatelessWidget {
  const FavoriteStationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorite Stations',
            style: TextStyle(fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: StreamBuilder<Set<String>>(
        stream: FavoritesService.instance.favoritesStream,
        builder: (context, favSnap) {
          final favIds = favSnap.data ?? {};

          if (favSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (favIds.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.favorite_border_rounded,
                      size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No favorite stations yet',
                      style: TextStyle(fontSize: 16, color: Colors.grey)),
                  SizedBox(height: 6),
                  Text('Tap the heart icon on any station to save it',
                      style: TextStyle(fontSize: 13, color: Colors.grey)),
                ],
              ),
            );
          }

          // Fetch station docs + TPE counts
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('stations')
                .snapshots(),
            builder: (context, stationSnap) {
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('tpes')
                    .snapshots(),
                builder: (context, tpeSnap) {
                  final stationDocs = stationSnap.data?.docs ?? [];
                  final tpeDocs = tpeSnap.data?.docs ?? [];

                  // Group TPE counts by station
                  final tpeCounts = <String, _TpeCounts>{};
                  for (final doc in tpeDocs) {
                    final data = doc.data()! as Map<String, dynamic>;
                    final sid = data['stationId'] as String? ?? '';
                    if (sid.isEmpty) continue;
                    tpeCounts.putIfAbsent(sid, () => _TpeCounts());
                    tpeCounts[sid]!.total++;
                    if ((data['status'] as String?) == 'Active') {
                      tpeCounts[sid]!.active++;
                    }
                  }

                  // Filter to favorites only
                  final favStations = stationDocs
                      .where((d) => favIds.contains(d.id))
                      .toList();

                  if (favStations.isEmpty) {
                    return const Center(
                      child: Text('Favorite stations not found',
                          style: TextStyle(color: Colors.grey)),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: favStations.length,
                    itemBuilder: (context, i) {
                      final doc = favStations[i];
                      final data = doc.data()! as Map<String, dynamic>;
                      final name =
                          data['name'] as String? ?? 'Unknown';
                      final location =
                          data['location'] as String? ?? '';
                      final counts = tpeCounts[doc.id];
                      final active = counts?.active ?? 0;
                      final total = counts?.total ?? 0;

                      return _FavoriteCard(
                        stationId: doc.id,
                        name: name,
                        location: location,
                        active: active,
                        total: total,
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({
    required this.stationId,
    required this.name,
    required this.location,
    required this.active,
    required this.total,
  });

  final String stationId;
  final String name;
  final String location;
  final int active;
  final int total;

  @override
  Widget build(BuildContext context) {
    final available = active > 0;
    final statusColor =
        available ? const Color(0xFF00C48C) : const Color(0xFFFF3B3B);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            // Station icon
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(Icons.local_gas_station_rounded,
                  color: statusColor, size: 24),
            ),
            const SizedBox(width: 12),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(location,
                      style: const TextStyle(
                          color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          available ? 'Available' : 'Unavailable',
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$active / $total TPE active',
                        style: const TextStyle(
                            color: Colors.grey, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Remove favorite
            IconButton(
              onPressed: () async {
                await FavoritesService.instance.toggle(stationId);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Removed from favorites'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              icon: const Icon(Icons.favorite_rounded,
                  color: Color(0xFFFF3B3B)),
              tooltip: 'Remove',
            ),
          ],
        ),
      ),
    );
  }
}

class _TpeCounts {
  int total = 0;
  int active = 0;
}
