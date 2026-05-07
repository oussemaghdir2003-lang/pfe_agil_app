import 'package:cloud_firestore/cloud_firestore.dart';

enum ClientReportType { tpe, station }

class ClientReport {
  const ClientReport({
    required this.id,
    required this.type,
    required this.issueType,
    required this.stationId,
    required this.description,
    required this.createdAt,
    required this.createdBy,
    required this.isVisible,
    this.tpeId,
  });

  final String id;
  final ClientReportType type;
  final String issueType;
  final String? tpeId;
  final String stationId;
  final String description;
  final DateTime createdAt;
  final String createdBy;
  final bool isVisible;

  bool get isTpeReport => type == ClientReportType.tpe;

  String get typeLabel => isTpeReport ? 'TPE' : 'Station';

  factory ClientReport.fromMap(Map<String, dynamic> map, String id) {
    final typeValue = (map['type'] as String? ?? '').toLowerCase();

    return ClientReport(
      id: map['id'] as String? ?? id,
      type: typeValue == 'station'
          ? ClientReportType.station
          : ClientReportType.tpe,
      issueType: map['issueType'] as String? ?? 'Other',
      tpeId: map['tpeId'] as String?,
      stationId: map['stationId'] as String? ?? '',
      description: map['description'] as String? ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: map['createdBy'] as String? ?? '',
      isVisible: map['isVisible'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'issueType': issueType,
      'tpeId': tpeId,
      'stationId': stationId,
      'description': description,
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
      'isVisible': isVisible,
    };
  }
}
