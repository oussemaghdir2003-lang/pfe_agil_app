import 'package:cloud_firestore/cloud_firestore.dart';

class Tpe {
  final String id;
  final String stationId;
  final String status;
  final String? technicianId;
  final DateTime? updatedAt;

  const Tpe({
    required this.id,
    required this.stationId,
    required this.status,
    this.technicianId,
    this.updatedAt,
  });

  factory Tpe.fromMap(Map<String, dynamic> map, String id) {
    return Tpe(
      id: id,
      stationId: map['stationId'] as String,
      status: map['status'] as String,
      technicianId: map['technicianId'] as String?,
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'stationId': stationId,
      'status': status,
      'technicianId': technicianId ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
