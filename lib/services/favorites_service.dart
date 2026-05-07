import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Manages favorite stations for the current user.
/// Stored in Firestore: users/{uid}/favorites/{stationId}.
class FavoritesService {
  FavoritesService._();
  static final instance = FavoritesService._();

  final _db = FirebaseFirestore.instance;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _col {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('users').doc(uid).collection('favorites');
  }

  /// Stream of favorite station IDs.
  Stream<Set<String>> get favoritesStream {
    final col = _col;
    if (col == null) return Stream.value({});
    return col.snapshots().map(
        (snap) => snap.docs.map((d) => d.id).toSet());
  }

  /// One-time fetch of favorite IDs.
  Future<Set<String>> getFavorites() async {
    final col = _col;
    if (col == null) return {};
    final snap = await col.get();
    return snap.docs.map((d) => d.id).toSet();
  }

  /// Toggle a station favorite on/off. Returns the new state.
  Future<bool> toggle(String stationId) async {
    final col = _col;
    if (col == null) return false;
    final doc = col.doc(stationId);
    final exists = (await doc.get()).exists;
    if (exists) {
      await doc.delete();
      return false;
    } else {
      await doc.set({'addedAt': FieldValue.serverTimestamp()});
      return true;
    }
  }

  Future<bool> isFavorite(String stationId) async {
    final col = _col;
    if (col == null) return false;
    return (await col.doc(stationId).get()).exists;
  }
}
