import 'package:cloud_firestore/cloud_firestore.dart';

class Incident {
  final String id;
  final String tpeId;
  final String description;
  final DateTime date;

  const Incident({
    required this.id,
    required this.tpeId,
    required this.description,
    required this.date,
  });

  factory Incident.fromMap(Map<String, dynamic> map, String id) {
    return Incident(
      id: id,
      tpeId: map['tpeId'] as String,
      description: map['description'] as String,
      date: (map['date'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tpeId': tpeId,
      'description': description,
      'date': Timestamp.fromDate(date),
    };
  }
}
