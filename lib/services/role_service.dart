import 'package:flutter/material.dart';

import '../models/app_user.dart';
import 'auth_service.dart';

/// Centralized role-based access control.
///
/// Call [RoleService.instance.init()] after login.  
/// Then use [RoleService.instance.role] or the `can*` getters anywhere.
class RoleService extends ChangeNotifier {
  RoleService._();
  static final instance = RoleService._();

  final _authService = AuthService();

  AppUser? _currentUser;
  bool _loaded = false;

  AppUser? get currentUser => _currentUser;
  bool get loaded => _loaded;
  UserRole get role => _currentUser?.role ?? UserRole.technician;
  String get displayName => _currentUser?.name ?? 'User';

  String get roleName {
    switch (role) {
      case UserRole.admin:
        return 'Administrator';
      case UserRole.technician:
        return 'Technician';
      case UserRole.station_chef:
        return 'Station Chef';
      case UserRole.client:
        return 'Client';
    }
  }

  IconData get roleIcon {
    switch (role) {
      case UserRole.admin:
        return Icons.admin_panel_settings_rounded;
      case UserRole.technician:
        return Icons.engineering_rounded;
      case UserRole.station_chef:
        return Icons.store_rounded;
      case UserRole.client:
        return Icons.person_rounded;
    }
  }

  Color get roleColor {
    switch (role) {
      case UserRole.admin:
        return const Color(0xFF3A86FF);
      case UserRole.technician:
        return const Color(0xFFFF7A00);
      case UserRole.station_chef:
        return const Color(0xFF00C48C);
      case UserRole.client:
        return const Color(0xFF9B59B6);
    }
  }

  // ── Permissions ────────────────────────────────────────────────────

  bool get canAddTpe => role == UserRole.admin;
  bool get canEditTpe => role == UserRole.admin;
  bool get canDeleteTpe => role == UserRole.admin;

  bool get canManageStations => role == UserRole.admin;
  bool get canManageTechnicians => role == UserRole.admin;

  bool get canAssignRepair => role == UserRole.admin;
  bool get canMarkRepairFixed =>
      role == UserRole.admin || role == UserRole.technician;
  bool get canUpdateRepairStatus =>
      role == UserRole.admin || role == UserRole.technician;

  bool get canReportIssue => role == UserRole.client;
  bool get canModerateReports => role == UserRole.admin;

  // ── Lifecycle ─────────────────────────────────────────────────────

  Future<void> init() async {
    final uid = AuthService().currentUid;
    if (uid == null) {
      _currentUser = null;
      _loaded = true;
      notifyListeners();
      return;
    }

    try {
      _currentUser = await _authService.getAppUser(uid);
    } catch (_) {
      _currentUser = null;
    }
    _loaded = true;
    notifyListeners();
  }

  void clear() {
    _currentUser = null;
    _loaded = false;
    notifyListeners();
  }
}
