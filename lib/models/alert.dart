import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_user.dart';

enum AlertType {
  tpeOffline,
  repairOverdue,
  tpeStale,
  repairEscalated,
  clientReport,
  maintenanceUpdate,
}

enum AlertSeverity { warning, critical }

class AppAlert {
  const AppAlert({
    required this.id,
    required this.type,
    this.severity = AlertSeverity.warning,
    required this.tpeId,
    this.stationId = '',
    required this.stationName,
    required this.message,
    required this.createdAt,
    this.read = false,
    this.createdBy = '',
    this.reportId,
    this.reportType,
    this.audienceRoles = const [
      UserRole.admin,
      UserRole.technician,
      UserRole.station_chef,
    ],
  });

  final String id;
  final AlertType type;
  final AlertSeverity severity;
  final String tpeId;
  final String stationId;
  final String stationName;
  final String message;
  final DateTime createdAt;
  final bool read;
  final String createdBy;
  final String? reportId;
  final String? reportType;
  final List<UserRole> audienceRoles;

  factory AppAlert.fromMap(Map<String, dynamic> map, String id) {
    final parsedAudienceRoles =
        (map['audienceRoles'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<String>()
            .map(
              (roleName) => UserRole.values.firstWhere(
                (role) => role.name == roleName,
                orElse: () => UserRole.client,
              ),
            )
            .toList();

    return AppAlert(
      id: id,
      type: _parseType(map['type'] as String? ?? ''),
      severity: map['severity'] == 'critical'
          ? AlertSeverity.critical
          : AlertSeverity.warning,
      tpeId: map['tpeId'] as String? ?? '',
      stationId: map['stationId'] as String? ?? '',
      stationName: map['stationName'] as String? ?? '',
      message: map['message'] as String? ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      read: map['read'] as bool? ?? false,
      createdBy: map['createdBy'] as String? ?? '',
      reportId: map['reportId'] as String?,
      reportType: map['reportType'] as String?,
      audienceRoles: parsedAudienceRoles.isEmpty
          ? const [
              UserRole.admin,
              UserRole.technician,
              UserRole.station_chef,
            ]
          : parsedAudienceRoles,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type.name,
      'severity': severity.name,
      'tpeId': tpeId,
      'stationId': stationId,
      'stationName': stationName,
      'message': message,
      'createdAt': FieldValue.serverTimestamp(),
      'read': read,
      'createdBy': createdBy,
      'reportId': reportId,
      'reportType': reportType,
      'audienceRoles': audienceRoles.map((role) => role.name).toList(),
    };
  }

  static AlertType _parseType(String value) {
    switch (value) {
      case 'repairOverdue':
        return AlertType.repairOverdue;
      case 'tpeStale':
        return AlertType.tpeStale;
      case 'repairEscalated':
        return AlertType.repairEscalated;
      case 'clientReport':
        return AlertType.clientReport;
      case 'maintenanceUpdate':
        return AlertType.maintenanceUpdate;
      default:
        return AlertType.tpeOffline;
    }
  }
}
