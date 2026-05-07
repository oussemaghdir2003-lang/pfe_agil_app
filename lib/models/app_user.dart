import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole {
  admin,
  technician,
  // ignore: constant_identifier_names
  station_chef,
  client,
}

class AppUser {
  final String id;
  final String name;
  final String email;
  final UserRole role;
  final bool isApproved;
  final String idCardImageBase64;
  final DateTime? idCardSubmittedAt;
  final DateTime? idCardReviewedAt;

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.isApproved = false,
    this.idCardImageBase64 = '',
    this.idCardSubmittedAt,
    this.idCardReviewedAt,
  });

  bool get requiresIdCard => role == UserRole.technician;
  bool get hasSubmittedIdCard => idCardImageBase64.trim().isNotEmpty;

  Uint8List? get idCardImageBytes {
    if (!hasSubmittedIdCard) return null;
    try {
      return base64Decode(idCardImageBase64);
    } catch (_) {
      return null;
    }
  }

  factory AppUser.fromMap(String id, Map<String, dynamic> map) {
    return AppUser(
      id: id,
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      role: UserRole.values.firstWhere(
        (r) => r.name == map['role'],
        orElse: () => UserRole.technician,
      ),
      isApproved: map['isApproved'] ?? false,
      idCardImageBase64: map['idCardImageBase64'] ?? '',
      idCardSubmittedAt: (map['idCardSubmittedAt'] as Timestamp?)?.toDate(),
      idCardReviewedAt: (map['idCardReviewedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'role': role.name,
      'isApproved': isApproved,
      'idCardImageBase64': idCardImageBase64,
      if (idCardSubmittedAt != null)
        'idCardSubmittedAt': Timestamp.fromDate(idCardSubmittedAt!),
      if (idCardReviewedAt != null)
        'idCardReviewedAt': Timestamp.fromDate(idCardReviewedAt!),
    };
  }
}
