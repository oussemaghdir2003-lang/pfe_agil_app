import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Computes a smart score for each station based on distance,
/// TPE availability, and recent incident count.
///
/// Lower score = better recommendation.
class StationScorer {
  StationScorer._();

  /// Fetches all data and returns scored results sorted best-first.
  ///
  /// [userLat]/[userLng] — user GPS coordinates.
  /// Returns a list of [ScoredStation] sorted from best to worst.
  static Future<List<ScoredStation>> score({
    required double userLat,
    required double userLng,
  }) async {
    final db = FirebaseFirestore.instance;

    // Fetch stations, tpes, incidents in parallel
    final results = await Future.wait([
      db.collection('stations').get(),
      db.collection('tpes').get(),
      db.collection('incidents').get(),
    ]);

    final stationSnap = results[0];
    final tpeSnap = results[1];
    final incidentSnap = results[2];

    // 1. Map tpeId → stationId
    final tpeToStation = <String, String>{};
    final stationTpeCounts = <String, _Counts>{};

    for (final doc in tpeSnap.docs) {
      final data = doc.data();
      final stationId = data['stationId'] as String? ?? '';
      if (stationId.isEmpty) continue;

      tpeToStation[doc.id] = stationId;
      stationTpeCounts.putIfAbsent(stationId, () => _Counts());
      stationTpeCounts[stationId]!.total++;

      final status = (data['status'] as String? ?? '').toLowerCase();
      if (status == 'active') {
        stationTpeCounts[stationId]!.active++;
      }
    }

    // 2. Count incidents per station (last 30 days)
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final stationIncidents = <String, int>{};

    for (final doc in incidentSnap.docs) {
      final data = doc.data();
      final tpeId = data['tpeId'] as String? ?? '';
      final stationId = tpeToStation[tpeId];
      if (stationId == null) continue;

      // Only count recent incidents
      final date = (data['date'] as Timestamp?)?.toDate();
      if (date != null && date.isBefore(cutoff)) continue;

      stationIncidents[stationId] = (stationIncidents[stationId] ?? 0) + 1;
    }

    // 3. Find max values for normalization
    double maxDist = 0;
    int maxIncidents = 1;

    final rawList = <_RawEntry>[];
    for (final doc in stationSnap.docs) {
      final data = doc.data();
      final lat = (data['latitude'] as num?)?.toDouble() ?? 0;
      final lng = (data['longitude'] as num?)?.toDouble() ?? 0;
      if (lat == 0 && lng == 0) continue;

      final counts = stationTpeCounts[doc.id];
      if (counts == null || counts.active == 0) continue;

      final dist = _haversineKm(userLat, userLng, lat, lng);
      final incidents = stationIncidents[doc.id] ?? 0;

      if (dist > maxDist) maxDist = dist;
      if (incidents > maxIncidents) maxIncidents = incidents;

      rawList.add(_RawEntry(
        id: doc.id,
        name: data['name'] as String? ?? 'Unknown',
        location: data['location'] as String? ?? '',
        latitude: lat,
        longitude: lng,
        distanceKm: dist,
        activeCount: counts.active,
        totalCount: counts.total,
        incidentCount: incidents,
      ));
    }

    if (rawList.isEmpty) return [];
    if (maxDist == 0) maxDist = 1;

    // 4. Score each station (0-100, lower is better)
    //    Weights: distance 40%, availability 35%, incidents 25%
    const wDist = 0.40;
    const wAvail = 0.35;
    const wIncident = 0.25;

    final scored = <ScoredStation>[];
    for (final e in rawList) {
      // Normalize distance: 0 (closest) → 1 (farthest)
      final normDist = e.distanceKm / maxDist;

      // Normalize availability: 1 (none active) → 0 (all active)
      final normAvail = 1.0 - (e.activeCount / e.totalCount);

      // Normalize incidents: 0 (no incidents) → 1 (most incidents)
      final normIncidents = e.incidentCount / maxIncidents;

      final score =
          (wDist * normDist + wAvail * normAvail + wIncident * normIncidents) *
              100;

      scored.add(ScoredStation(
        id: e.id,
        name: e.name,
        location: e.location,
        latitude: e.latitude,
        longitude: e.longitude,
        distanceKm: e.distanceKm,
        activeCount: e.activeCount,
        totalCount: e.totalCount,
        incidentCount: e.incidentCount,
        score: score,
      ));
    }

    // Sort: lowest score = best
    scored.sort((a, b) => a.score.compareTo(b.score));
    return scored;
  }

  // ── Haversine ─────────────────────────────────────────────────────
  static double _haversineKm(
      double lat1, double lon1, double lat2, double lon2) {
    const R = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) * cos(_deg2rad(lat2)) *
            sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  static double _deg2rad(double deg) => deg * (pi / 180);
}

// ── Results ─────────────────────────────────────────────────────────────

class ScoredStation {
  final String id;
  final String name;
  final String location;
  final double latitude;
  final double longitude;
  final double distanceKm;
  final int activeCount;
  final int totalCount;
  final int incidentCount;

  /// 0–100; lower is better.
  final double score;

  const ScoredStation({
    required this.id,
    required this.name,
    required this.location,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    required this.activeCount,
    required this.totalCount,
    required this.incidentCount,
    required this.score,
  });

  bool get isBest => false; // set externally via list position
}

// ── Internal helpers ────────────────────────────────────────────────────

class _Counts {
  int total = 0;
  int active = 0;
}

class _RawEntry {
  final String id;
  final String name;
  final String location;
  final double latitude;
  final double longitude;
  final double distanceKm;
  final int activeCount;
  final int totalCount;
  final int incidentCount;

  _RawEntry({
    required this.id,
    required this.name,
    required this.location,
    required this.latitude,
    required this.longitude,
    required this.distanceKm,
    required this.activeCount,
    required this.totalCount,
    required this.incidentCount,
  });
}
