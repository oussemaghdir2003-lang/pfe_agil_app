import 'package:cloud_firestore/cloud_firestore.dart';

class Repair {
  final String id;
  final String tpeId;
  final String technicianId;
  final String status;
  final DateTime startDate;
  final int estimatedTime;

  const Repair({
    required this.id,
    required this.tpeId,
    required this.technicianId,
    required this.status,
    required this.startDate,
    required this.estimatedTime,
  });

  factory Repair.fromMap(Map<String, dynamic> map, String id) {
    return Repair(
      id: id,
      tpeId: map['tpeId'] as String,
      technicianId: map['technicianId'] as String,
      status: map['status'] as String,
      startDate: (map['startDate'] as Timestamp).toDate(),
      estimatedTime: map['estimatedTime'] as int,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tpeId': tpeId,
      'technicianId': technicianId,
      'status': status,
      'startDate': Timestamp.fromDate(startDate),
      'estimatedTime': estimatedTime,
    };
  }
}
