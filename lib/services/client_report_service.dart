import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/alert.dart';
import '../models/app_user.dart';
import '../models/client_report.dart';
import 'role_service.dart';

class ClientReportService {
  ClientReportService._();

  static final instance = ClientReportService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<List<ClientReport>> visibleReportsStream() {
    return _db
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => ClientReport.fromMap(doc.data(), doc.id))
              .where((report) => report.isVisible)
              .toList(),
        );
  }

  Stream<List<ClientReport>> allReportsStream() {
    return _db
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => ClientReport.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Future<void> createTpeReport({
    required String tpeId,
    required String issueType,
    String description = '',
  }) async {
    final user = _requireUser();
    final tpeDoc = await _db.collection('tpes').doc(tpeId).get();
    if (!tpeDoc.exists) {
      throw Exception('The scanned TPE could not be found.');
    }

    final stationId = tpeDoc.data()?['stationId'] as String? ?? '';
    if (stationId.isEmpty) {
      throw Exception('This TPE is not linked to a station.');
    }

    await _createReport(
      type: ClientReportType.tpe,
      issueType: issueType,
      stationId: stationId,
      tpeId: tpeId,
      description: description,
      user: user,
    );
  }

  Future<void> createStationReport({
    required String stationId,
    required String issueType,
    String description = '',
  }) async {
    final user = _requireUser();
    final stationDoc = await _db.collection('stations').doc(stationId).get();
    if (!stationDoc.exists) {
      throw Exception('The selected station could not be found.');
    }

    await _createReport(
      type: ClientReportType.station,
      issueType: issueType,
      stationId: stationId,
      description: description,
      user: user,
    );
  }

  Future<void> setVisibility(String reportId, {required bool isVisible}) {
    return _db.collection('reports').doc(reportId).update({
      'isVisible': isVisible,
    });
  }

  Future<void> _createReport({
    required ClientReportType type,
    required String issueType,
    required String stationId,
    required AppUser user,
    String? tpeId,
    String description = '',
  }) async {
    final reportRef = _db.collection('reports').doc();
    final report = ClientReport(
      id: reportRef.id,
      type: type,
      issueType: issueType,
      tpeId: tpeId,
      stationId: stationId,
      description: description.trim(),
      createdAt: DateTime.now(),
      createdBy: user.id,
      isVisible: true,
    );

    final stationName = await _getStationName(stationId);
    final alert = AppAlert(
      id: 'report_${reportRef.id}',
      type: AlertType.clientReport,
      severity: AlertSeverity.warning,
      tpeId: tpeId ?? '',
      stationId: stationId,
      stationName: stationName,
      message: _buildAlertMessage(report, stationName),
      createdAt: report.createdAt,
      createdBy: user.id,
      reportId: report.id,
      reportType: report.type.name,
      audienceRoles: const [
        UserRole.client,
        UserRole.admin,
        UserRole.station_chef,
        UserRole.technician,
      ],
    );

    final batch = _db.batch();
    batch.set(reportRef, report.toMap());
    batch.set(_db.collection('alerts').doc(alert.id), alert.toMap());
    await batch.commit();
  }

  String _buildAlertMessage(ClientReport report, String stationName) {
    final base = report.isTpeReport
        ? 'New TPE report at $stationName'
        : 'New station report at $stationName';

    if (report.description.isEmpty) {
      return '$base: ${report.issueType}';
    }

    return '$base: ${report.issueType} - ${report.description}';
  }

  Future<String> _getStationName(String stationId) async {
    final stationDoc = await _db.collection('stations').doc(stationId).get();
    return stationDoc.data()?['name'] as String? ?? 'Unknown station';
  }

  AppUser _requireUser() {
    final user = RoleService.instance.currentUser;
    if (user == null) {
      throw Exception('You must be logged in to send a report.');
    }
    return user;
  }
}
