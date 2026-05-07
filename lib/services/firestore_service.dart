import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/agil_station_seed.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const _demoStationToOfficialStationId = {
    'station-001': 'tunis-av-republique-tunis',
    'station-002': 'ariana-ariana-ariana',
    'station-003': 'sousse-sousse-republique-sousse',
    'station-004': 'sfaoui-sfaoui-gp1-sfaoui',
    'station-005': 'bizerte-bizerte-bizerte',
    'station-006': 'nabeul-nabeul-nabeul',
    'station-007': 'monastir-monastir-monastir',
    'station-008': 'gabes-gabes-ville-gabes-ville',
  };

  Stream<QuerySnapshot> getTpes() {
    return _db.collection('tpes').snapshots();
  }

  Future<void> updateTpeStatus(String tpeId, String status) {
    return _db.collection('tpes').doc(tpeId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getStations() {
    return _db.collection('stations').snapshots();
  }

  Future<String> getStationName(String stationId) async {
    final doc = await _db.collection('stations').doc(stationId).get();
    return doc.data()?['name'] ?? 'Unknown';
  }

  Stream<QuerySnapshot> getIncidents() {
    return _db
        .collection('incidents')
        .orderBy('date', descending: true)
        .snapshots();
  }

  Future<void> addIncident(Map<String, dynamic> data) {
    return _db.collection('incidents').add(data);
  }

  Stream<QuerySnapshot> getRepairs() {
    return _db.collection('repairs').snapshots();
  }

  Future<void> addRepair(Map<String, dynamic> data) {
    return _db.collection('repairs').add(data);
  }

  Future<void> updateRepair(String repairId, Map<String, dynamic> data) {
    return _db.collection('repairs').doc(repairId).update(data);
  }

  Stream<QuerySnapshot> getTechnicians() {
    return _db.collection('technicians').snapshots();
  }

  Future<void> syncAgilStations() async {
    final metaRef = _db.collection('app_meta').doc('agilStations');
    final metaSnapshot = await metaRef.get();
    final currentVersion = metaSnapshot.data()?['version'] as String?;

    if (currentVersion != kAgilStationsDatasetVersion) {
      final batch = _db.batch();

      for (final station in kAgilStations) {
        batch.set(
          _db.collection('stations').doc(station.id),
          station.toMap(),
          SetOptions(merge: true),
        );
      }

      batch.set(metaRef, {
        'version': kAgilStationsDatasetVersion,
        'count': kAgilStations.length,
        'syncedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await batch.commit();
    }

    await _migrateLegacyStations();
  }

  Future<void> _migrateLegacyStations() async {
    final legacyStationIds = _demoStationToOfficialStationId.keys.toList();
    final tpeSnapshot = await _db
        .collection('tpes')
        .where('stationId', whereIn: legacyStationIds)
        .get();

    final batch = _db.batch();
    var hasChanges = false;

    for (final doc in tpeSnapshot.docs) {
      final data = doc.data();
      final currentStationId = data['stationId'] as String? ?? '';
      final officialStationId =
          _demoStationToOfficialStationId[currentStationId];
      if (officialStationId == null) continue;

      batch.update(doc.reference, {'stationId': officialStationId});
      hasChanges = true;
    }

    for (final legacyStationId in legacyStationIds) {
      batch.delete(_db.collection('stations').doc(legacyStationId));
      hasChanges = true;
    }

    if (hasChanges) {
      await batch.commit();
    }
  }

  Future<void> seedData() async {
    await syncAgilStations();

    final tpeSnapshot = await _db.collection('tpes').limit(1).get();
    if (tpeSnapshot.docs.isNotEmpty) return;

    final batch = _db.batch();

    final tpes = [
      {
        'stationId': _demoStationToOfficialStationId['station-001'],
        'status': 'Active',
      },
      {
        'stationId': _demoStationToOfficialStationId['station-002'],
        'status': 'In repair',
      },
      {
        'stationId': _demoStationToOfficialStationId['station-003'],
        'status': 'Active',
      },
      {
        'stationId': _demoStationToOfficialStationId['station-004'],
        'status': 'Out of service',
      },
      {
        'stationId': _demoStationToOfficialStationId['station-005'],
        'status': 'Active',
      },
      {
        'stationId': _demoStationToOfficialStationId['station-006'],
        'status': 'In repair',
      },
      {
        'stationId': _demoStationToOfficialStationId['station-007'],
        'status': 'Active',
      },
      {
        'stationId': _demoStationToOfficialStationId['station-008'],
        'status': 'Out of service',
      },
    ];

    for (var i = 0; i < tpes.length; i++) {
      final id = 'TPE-${(i + 1).toString().padLeft(3, '0')}';
      batch.set(_db.collection('tpes').doc(id), tpes[i]);
    }

    final technicians = {
      'tech-001': {'name': 'Ahmed Ben Ali'},
      'tech-002': {'name': 'Sami Trabelsi'},
      'tech-003': {'name': 'Youssef Gharbi'},
      'tech-004': {'name': 'Nabil Mansour'},
    };

    for (final entry in technicians.entries) {
      batch.set(_db.collection('technicians').doc(entry.key), entry.value);
    }

    batch.set(_db.collection('repairs').doc(), {
      'tpeId': 'TPE-002',
      'technicianId': 'tech-001',
      'status': 'In progress',
      'startDate': Timestamp.now(),
      'estimatedTime': 3,
    });
    batch.set(_db.collection('repairs').doc(), {
      'tpeId': 'TPE-004',
      'technicianId': '',
      'status': 'Pending',
      'startDate': Timestamp.now(),
      'estimatedTime': 0,
    });
    batch.set(_db.collection('repairs').doc(), {
      'tpeId': 'TPE-006',
      'technicianId': 'tech-002',
      'status': 'In progress',
      'startDate': Timestamp.now(),
      'estimatedTime': 5,
    });
    batch.set(_db.collection('repairs').doc(), {
      'tpeId': 'TPE-008',
      'technicianId': '',
      'status': 'Pending',
      'startDate': Timestamp.now(),
      'estimatedTime': 0,
    });

    await batch.commit();
  }
}
