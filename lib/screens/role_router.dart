import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/alert_service.dart';
import '../services/auth_service.dart';
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';
import 'admin_dashboard.dart';
import 'client_dashboard.dart';
import 'login_screen.dart';
import 'pending_approval_screen.dart';
import 'station_dashboard.dart';
import 'technician_dashboard.dart';
import 'technician_id_verification_screen.dart';

class RoleRouter extends StatefulWidget {
  const RoleRouter({super.key});

  @override
  State<RoleRouter> createState() => _RoleRouterState();
}

class _RoleRouterState extends State<RoleRouter> {
  final _authService = AuthService();

  @override
  void initState() {
    super.initState();
    _resolveRole();
  }

  Future<void> _resolveRole() async {
    final uid = _authService.currentUid;
    if (uid == null) {
      _goTo(const LoginScreen());
      return;
    }

    await RoleService.instance.init();
    if (!mounted) return;

    final appUser = RoleService.instance.currentUser;
    if (appUser == null) {
      _goTo(const LoginScreen());
      return;
    }

    if (!appUser.isApproved) {
      if (appUser.requiresIdCard && !appUser.hasSubmittedIdCard) {
        _goTo(TechnicianIdVerificationScreen(user: appUser));
        return;
      }

      _goTo(PendingApprovalScreen(user: appUser));
      return;
    }

    if (RoleService.instance.role != UserRole.client) {
      AlertService.instance.start();
    }

    switch (RoleService.instance.role) {
      case UserRole.admin:
        _goTo(const AdminDashboard());
        return;
      case UserRole.technician:
        _goTo(const TechnicianDashboard());
        return;
      case UserRole.station_chef:
        _goTo(const StationDashboard());
        return;
      case UserRole.client:
        _goTo(const ClientDashboard());
        return;
    }
  }

  void _goTo(Widget screen) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LogoLoader(),
            const SizedBox(height: 24),
            Text(
              'Loading your workspace...',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
