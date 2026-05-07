import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/alert.dart';
import '../models/app_user.dart';
import 'role_service.dart';

/// Monitors Firestore collections and generates alerts for:
/// - TPEs going out of service
/// - Repairs pending/in-progress longer than 24 hours
class AlertService {
  AlertService._();

  static final instance = AlertService._();

  final _db = FirebaseFirestore.instance;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _tpeSub;
  Timer? _overdueTimer;

  final Map<String, String> _knownStatuses = {};
  bool _initialLoadDone = false;

  void start() {
    _listenToTpeChanges();
    _listenToOverdueRepairs();
  }

  void stop() {
    _tpeSub?.cancel();
    _overdueTimer?.cancel();
    _tpeSub = null;
    _overdueTimer = null;
    _knownStatuses.clear();
    _initialLoadDone = false;
  }

  void _listenToTpeChanges() {
    _tpeSub ??= _db.collection('tpes').snapshots().listen((snap) async {
      final stationSnap = await _db.collection('stations').get();
      final stationMap = <String, String>{
        for (final doc in stationSnap.docs)
          doc.id: doc.data()['name'] as String? ?? 'Unknown station',
      };

      for (final doc in snap.docs) {
        final data = doc.data();
        final tpeId = doc.id;
        final status = data['status'] as String? ?? '';
        final stationId = data['stationId'] as String? ?? '';
        final stationName = stationMap[stationId] ?? 'Unknown station';
        final previousStatus = _knownStatuses[tpeId];

        _knownStatuses[tpeId] = status;

        if (!_initialLoadDone) continue;

        if (status == 'Out of service' &&
            previousStatus != null &&
            previousStatus != status) {
          await _createAlert(
            alertId: 'tpe_offline_$tpeId',
            type: AlertType.tpeOffline,
            tpeId: tpeId,
            stationId: stationId,
            stationName: stationName,
            message: '$tpeId at $stationName is now out of service',
          );
        }
      }

      _initialLoadDone = true;
    });
  }

  void _listenToOverdueRepairs() {
    _checkOverdueRepairs();
    _overdueTimer ??= Timer.periodic(
      const Duration(minutes: 15),
      (_) => _checkOverdueRepairs(),
    );
  }

  Future<void> _checkOverdueRepairs() async {
    try {
      final cutoff = DateTime.now().subtract(const Duration(hours: 24));
      final repairSnap = await _db.collection('repairs').get();
      final stationSnap = await _db.collection('stations').get();
      final stationMap = <String, String>{
        for (final doc in stationSnap.docs)
          doc.id: doc.data()['name'] as String? ?? 'Unknown station',
      };

      for (final doc in repairSnap.docs) {
        final data = doc.data();
        final status = data['status'] as String? ?? '';
        if (status != 'Pending' && status != 'In progress') continue;

        final startDate = (data['startDate'] as Timestamp?)?.toDate();
        if (startDate == null || startDate.isAfter(cutoff)) continue;

        final tpeId = data['tpeId'] as String? ?? '';
        if (tpeId.isEmpty) continue;

        final tpeDoc = await _db.collection('tpes').doc(tpeId).get();
        final stationId = tpeDoc.data()?['stationId'] as String? ?? '';
        final stationName = stationMap[stationId] ?? 'Unknown station';
        final hours = DateTime.now().difference(startDate).inHours;

        await _createAlert(
          alertId: 'repair_overdue_${doc.id}',
          type: AlertType.repairOverdue,
          tpeId: tpeId,
          stationId: stationId,
          stationName: stationName,
          message: '$tpeId repair overdue - $status for ${hours}h at $stationName',
        );
      }
    } catch (error) {
      debugPrint('Overdue repair check error: $error');
    }
  }

  Future<void> _createAlert({
    required String alertId,
    required AlertType type,
    required String tpeId,
    required String stationId,
    required String stationName,
    required String message,
  }) async {
    try {
      final alert = AppAlert(
        id: alertId,
        type: type,
        tpeId: tpeId,
        stationId: stationId,
        stationName: stationName,
        message: message,
        createdAt: DateTime.now(),
        audienceRoles: const [
          UserRole.admin,
          UserRole.technician,
          UserRole.station_chef,
        ],
      );

      await _db.collection('alerts').doc(alertId).set(alert.toMap());
    } catch (error) {
      debugPrint('Failed to create alert: $error');
    }
  }

  Future<void> markRead(String alertId) {
    return _db.collection('alerts').doc(alertId).update({'read': true});
  }

  Future<void> markAllRead() async {
    final alerts = await alertsStream().first;
    final unreadAlerts = alerts.where((alert) => !alert.read).toList();
    final batch = _db.batch();

    for (final alert in unreadAlerts) {
      batch.update(_db.collection('alerts').doc(alert.id), {'read': true});
    }

    await batch.commit();
  }

  Stream<int> unreadCountStream() {
    return alertsStream().map(
      (alerts) => alerts.where((alert) => !alert.read).length,
    );
  }

  Stream<List<AppAlert>> alertsStream() {
    return _db
        .collection('alerts')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => AppAlert.fromMap(doc.data(), doc.id))
              .where(_isVisibleToCurrentRole)
              .toList(),
        );
  }

  Future<void> deleteAlert(String alertId) {
    return _db.collection('alerts').doc(alertId).delete();
  }

  Future<void> clearAll() async {
    final visibleAlerts = await alertsStream().first;
    final batch = _db.batch();

    for (final alert in visibleAlerts) {
      batch.delete(_db.collection('alerts').doc(alert.id));
    }

    await batch.commit();
  }

  bool _isVisibleToCurrentRole(AppAlert alert) {
    final user = RoleService.instance.currentUser;
    if (user == null) return false;

    if (!alert.audienceRoles.contains(user.role)) {
      return false;
    }

    if (user.role == UserRole.client) {
      return alert.type == AlertType.clientReport && alert.createdBy != user.id;
    }

    return true;
  }
}
