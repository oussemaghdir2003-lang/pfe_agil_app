import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/app_user.dart';
import 'firestore_service.dart';

/// Checks if an exception is caused by the reCAPTCHA Enterprise
/// CONFIGURATION_NOT_FOUND issue.
bool _isRecaptchaError(Object e) {
  final str = e.toString();
  return str.contains('CONFIGURATION_NOT_FOUND') ||
      str.contains('configuration-not-found') ||
      str.contains('RecaptchaAction') ||
      str.contains('recaptcha') ||
      (e is FirebaseAuthException &&
          (e.code == 'internal-error' ||
              e.code == 'unknown' ||
              e.code == 'configuration-not-found'));
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String get _apiKey => Firebase.app().options.apiKey;

  // ── Fixed admin account ─────────────────────────────────────────
  static const _adminEmail = 'admin@agil.com';
  static const _adminPassword = 'azerty';

  /// Ensures the admin account exists in both Firebase Auth and Firestore.
  /// Called once on app startup. No-op if the doc already exists.
  Future<void> ensureAdminExists() async {
    try {
      // Try to sign in to get the UID
      String? uid;
      try {
        final cred = await _auth.signInWithEmailAndPassword(
          email: _adminEmail,
          password: _adminPassword,
        );
        uid = cred.user?.uid;
      } catch (e) {
        if (_isRecaptchaError(e)) {
          // REST fallback
          final data = await _restPost('signInWithPassword', {
            'email': _adminEmail,
            'password': _adminPassword,
            'returnSecureToken': true,
          });
          uid = data['localId'] as String?;
        } else if (e is FirebaseAuthException && e.code == 'user-not-found') {
          // Create the account
          try {
            final cred = await _auth.createUserWithEmailAndPassword(
              email: _adminEmail,
              password: _adminPassword,
            );
            uid = cred.user?.uid;
          } catch (e2) {
            if (!_isRecaptchaError(e2)) rethrow;
            final data = await _restPost('signUp', {
              'email': _adminEmail,
              'password': _adminPassword,
              'returnSecureToken': true,
            });
            uid = data['localId'] as String?;
          }
        } else {
          rethrow;
        }
      }

      if (uid == null) return;

      // Write admin doc if missing
      final doc = await _firestore.collection('users').doc(uid).get();
      if (!doc.exists) {
        await _firestore.collection('users').doc(uid).set({
          'name': 'Admin',
          'email': _adminEmail,
          'role': 'admin',
          'isApproved': true,
        });
        debugPrint('Admin Firestore doc created.');
      } else if (doc.data()?['isApproved'] != true) {
        await _firestore.collection('users').doc(uid).update({
          'isApproved': true,
        });
      }

      // Seed data while we have an authenticated session
      try {
        await FirestoreService().seedData();
      } catch (e) {
        debugPrint('Seed during admin bootstrap: $e');
      }

      // Sign out — the admin bootstrap shouldn't leave a session
      await _auth.signOut();
      _restUid = null;
      _restEmail = null;
      debugPrint('Admin account verified.');
    } catch (e) {
      debugPrint('Admin bootstrap error: $e');
    }
  }

  // ── REST session state (fallback when native SDK fails) ─────────
  static String? _restUid;
  static String? _restEmail;

  /// Returns the current user UID — prefers native SDK, falls back to REST.
  String? get currentUid => _auth.currentUser?.uid ?? _restUid;

  /// Returns the current user email.
  String? get currentEmail => _auth.currentUser?.email ?? _restEmail;

  /// Whether the user is authenticated (native or REST).
  bool get isAuthenticated => currentUid != null;

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // ── REST API helper (cross-platform) ──────────────────────────────

  Future<Map<String, dynamic>> _restPost(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    final url = Uri.parse(
      'https://identitytoolkit.googleapis.com/v1/accounts:$endpoint?key=$_apiKey',
    );
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    debugPrint('REST $endpoint → ${response.statusCode}: ${response.body}');
    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (data.containsKey('error')) {
      final err = data['error'] as Map<String, dynamic>;
      final msg = err['message'] as String? ?? 'Unknown error';
      throw FirebaseAuthException(code: _mapRestError(msg), message: msg);
    }
    return data;
  }

  String _mapRestError(String msg) {
    if (msg.contains('EMAIL_NOT_FOUND')) return 'user-not-found';
    if (msg.contains('INVALID_PASSWORD')) return 'wrong-password';
    if (msg.contains('INVALID_LOGIN_CREDENTIALS')) return 'invalid-credential';
    if (msg.contains('EMAIL_EXISTS')) return 'email-already-in-use';
    if (msg.contains('WEAK_PASSWORD')) return 'weak-password';
    if (msg.contains('TOO_MANY_ATTEMPTS')) return 'too-many-requests';
    return 'unknown';
  }

  // ── Public API ──────────────────────────────────────────────────────

  Future<void> login(String email, String password) async {
    final trimmedEmail = email.trim();

    // Try native SDK first
    try {
      await _auth.signInWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      _restUid = null;
      _restEmail = null;
      return;
    } catch (e) {
      debugPrint('Native sign-in error (${e.runtimeType}): $e');
      if (!_isRecaptchaError(e)) rethrow;
    }

    // ── REST fallback ──────────────────────────────────────────────
    debugPrint('Using REST API fallback for sign-in...');
    final data = await _restPost('signInWithPassword', {
      'email': trimmedEmail,
      'password': password,
      'returnSecureToken': true,
    });

    _restUid = data['localId'] as String;
    _restEmail = data['email'] as String;
    debugPrint('REST sign-in OK: uid=$_restUid');
  }

  /// Roles that users are allowed to self-assign during registration.
  static const _allowedRegistrationRoles = {
    UserRole.technician,
    UserRole.station_chef,
    UserRole.client,
  };

  Future<void> register(
    String email,
    String password, {
    required String name,
    required UserRole role,
  }) async {
    // Block admin (or any disallowed role) registration
    if (!_allowedRegistrationRoles.contains(role)) {
      throw Exception('Registration with role "${role.name}" is not allowed.');
    }

    final trimmedEmail = email.trim();
    String? uid;

    // Try native SDK first
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      uid = credential.user!.uid;
      _restUid = null;
      _restEmail = null;
    } catch (e) {
      debugPrint('Native sign-up error (${e.runtimeType}): $e');
      if (!_isRecaptchaError(e)) rethrow;

      // ── REST fallback ────────────────────────────────────────────
      debugPrint('Using REST API fallback for sign-up...');
      final data = await _restPost('signUp', {
        'email': trimmedEmail,
        'password': password,
        'returnSecureToken': true,
      });

      uid = data['localId'] as String;
      _restUid = uid;
      _restEmail = data['email'] as String;
      debugPrint('REST sign-up OK: uid=$uid');
    }

    final user = AppUser(
      id: uid,
      name: name.trim(),
      email: trimmedEmail,
      role: role,
    );

    await _firestore.collection('users').doc(user.id).set(user.toMap());
  }

  Future<AppUser?> getAppUser(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (!doc.exists) return null;
    return AppUser.fromMap(doc.id, doc.data()!);
  }

  Future<void> submitTechnicianIdCard(String base64Image) async {
    final uid = currentUid;
    if (uid == null) {
      throw Exception('You must be logged in to submit an ID card.');
    }

    final normalizedImage = base64Image.trim();
    if (normalizedImage.isEmpty) {
      throw Exception('Please capture your ID card before submitting.');
    }

    await _firestore.collection('users').doc(uid).update({
      'idCardImageBase64': normalizedImage,
      'idCardSubmittedAt': FieldValue.serverTimestamp(),
      'idCardReviewedAt': FieldValue.delete(),
      'isApproved': false,
    });
  }

  Future<void> logout() async {
    _restUid = null;
    _restEmail = null;
    await _auth.signOut();
  }

  Future<void> updateProfileName(String name) async {
    final uid = currentUid;
    if (uid == null) {
      throw Exception('You must be logged in to update your profile.');
    }

    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw Exception('Name cannot be empty.');
    }

    await _firestore.collection('users').doc(uid).update({'name': trimmedName});

    if (_auth.currentUser != null) {
      await _auth.currentUser!.updateDisplayName(trimmedName);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final email = currentEmail;
    if (email == null) {
      throw Exception('You must be logged in to change your password.');
    }

    if (_auth.currentUser != null) {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await _auth.currentUser!.reauthenticateWithCredential(credential);
      await _auth.currentUser!.updatePassword(newPassword);
      return;
    }

    final signInData = await _restPost('signInWithPassword', {
      'email': email,
      'password': currentPassword,
      'returnSecureToken': true,
    });
    final idToken = signInData['idToken'] as String?;
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Could not validate your current password.');
    }

    await _restPost('update', {
      'idToken': idToken,
      'password': newPassword,
      'returnSecureToken': true,
    });
  }
}
