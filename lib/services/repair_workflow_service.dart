import 'package:cloud_firestore/cloud_firestore.dart';

class RepairWorkflowService {
  RepairWorkflowService._();

  static final instance = RepairWorkflowService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<QueryDocumentSnapshot<Map<String, dynamic>>?> _findOpenRepair(
    String tpeId,
  ) async {
    final snapshot = await _db
        .collection('repairs')
        .where('tpeId', isEqualTo: tpeId)
        .get();

    final openRepairs =
        snapshot.docs.where((doc) {
            final status = doc.data()['status'] as String? ?? '';
            return status != 'Fixed';
          }).toList()
          ..sort((a, b) => _sortDate(b.data()).compareTo(_sortDate(a.data())));

    return openRepairs.isEmpty ? null : openRepairs.first;
  }

  DateTime _sortDate(Map<String, dynamic> data) {
    final updatedAt = (data['updatedAt'] as Timestamp?)?.toDate();
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
    final startDate = (data['startDate'] as Timestamp?)?.toDate();
    return updatedAt ??
        createdAt ??
        startDate ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> ensureOpenRepairForBrokenTpe({
    required String tpeId,
    String status = 'Pending',
    String? notes,
  }) async {
    final existingRepair = await _findOpenRepair(tpeId);
    final normalizedNotes = notes?.trim() ?? '';

    if (existingRepair != null) {
      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (normalizedNotes.isNotEmpty) {
        updates['notes'] = normalizedNotes;
      }

      await existingRepair.reference.set(updates, SetOptions(merge: true));
      return;
    }

    await _db.collection('repairs').add({
      'tpeId': tpeId,
      'technicianId': '',
      'status': status,
      'startDate': Timestamp.now(),
      'estimatedTime': 0,
      if (normalizedNotes.isNotEmpty) 'notes': normalizedNotes,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> assignTechnician({
    required String tpeId,
    required String technicianId,
    required int estimatedHours,
  }) async {
    final existingRepair = await _findOpenRepair(tpeId);
    final repairRef =
        existingRepair?.reference ?? _db.collection('repairs').doc();
    final normalizedTechId = technicianId.trim();
    final hours = estimatedHours < 0 ? 0 : estimatedHours;
    final batch = _db.batch();

    final repairData = <String, dynamic>{
      'tpeId': tpeId,
      'technicianId': normalizedTechId,
      'status': normalizedTechId.isEmpty ? 'Pending' : 'In progress',
      'estimatedTime': hours,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (existingRepair == null) {
      repairData['startDate'] = Timestamp.now();
      repairData['createdAt'] = FieldValue.serverTimestamp();
      batch.set(repairRef, repairData);
    } else {
      batch.set(repairRef, repairData, SetOptions(merge: true));
    }

    batch.set(_db.collection('tpes').doc(tpeId), {
      'technicianId': normalizedTechId,
      if (normalizedTechId.isNotEmpty) 'status': 'In repair',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();
  }

  Future<void> syncRepairWithTpe({
    required String tpeId,
    required String status,
    String technicianId = '',
    int estimatedHours = 0,
  }) async {
    if (status == 'Active') {
      await markFixed(tpeId: tpeId);
      return;
    }

    final normalizedTechId = technicianId.trim();

    if (normalizedTechId.isNotEmpty) {
      await assignTechnician(
        tpeId: tpeId,
        technicianId: normalizedTechId,
        estimatedHours: estimatedHours,
      );
      return;
    }

    await ensureOpenRepairForBrokenTpe(tpeId: tpeId);
  }

  Future<void> markFixed({required String tpeId, String? repairId}) async {
    final batch = _db.batch();
    final repairRef = repairId != null && repairId.isNotEmpty
        ? _db.collection('repairs').doc(repairId)
        : (await _findOpenRepair(tpeId))?.reference;

    if (repairRef != null) {
      batch.set(repairRef, {
        'status': 'Fixed',
        'updatedAt': FieldValue.serverTimestamp(),
        'completedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    batch.set(_db.collection('tpes').doc(tpeId), {
      'status': 'Active',
      'technicianId': '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();
  }
}
