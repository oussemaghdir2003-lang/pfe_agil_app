import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/role_service.dart';

/// Wraps a child screen and blocks access if the current user's role
/// is not in [allowedRoles]. Shows an "Access denied" message and
/// auto-pops after a short delay.
class RouteGuard extends StatefulWidget {
  final Widget child;
  final List<UserRole> allowedRoles;

  const RouteGuard({
    super.key,
    required this.child,
    required this.allowedRoles,
  });

  @override
  State<RouteGuard> createState() => _RouteGuardState();
}

class _RouteGuardState extends State<RouteGuard> {
  @override
  void initState() {
    super.initState();
    final role = RoleService.instance.role;
    if (!widget.allowedRoles.contains(role)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.lock_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                    child: Text('Access denied. Insufficient permissions.')),
              ],
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            duration: const Duration(seconds: 3),
          ),
        );
        Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = RoleService.instance.role;
    if (!widget.allowedRoles.contains(role)) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded, size: 64, color: Colors.red),
              SizedBox(height: 16),
              Text('Access Denied',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.red)),
              SizedBox(height: 8),
              Text('You do not have permission to view this page.',
                  style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }
    return widget.child;
  }
}
