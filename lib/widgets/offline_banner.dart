import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/connectivity_service.dart';

/// A banner that shows offline status and pending writes count.
/// Wraps around the main app body in the home screen.
class OfflineAwareBanner extends StatefulWidget {
  final Widget child;
  const OfflineAwareBanner({super.key, required this.child});

  @override
  State<OfflineAwareBanner> createState() => _OfflineAwareBannerState();
}

class _OfflineAwareBannerState extends State<OfflineAwareBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slideController;
  late final Animation<Offset> _slideAnimation;
  bool _wasOffline = false;
  bool _showReconnected = false;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOut,
    ));

    ConnectivityService.instance.addListener(_onConnectivityChange);
  }

  void _onConnectivityChange() {
    final isOnline = ConnectivityService.instance.isOnline;
    if (!isOnline) {
      _wasOffline = true;
      _slideController.forward();
    } else {
      _slideController.reverse();
      if (_wasOffline) {
        _wasOffline = false;
        setState(() => _showReconnected = true);
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _showReconnected = false);
        });
      }
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ConnectivityService.instance.removeListener(_onConnectivityChange);
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = ConnectivityService.instance.isOnline;

    return Column(
      children: [
        // Offline banner
        SlideTransition(
          position: _slideAnimation,
          child: _OfflineBanner(isOnline: isOnline),
        ),

        // Reconnected toast
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          child: _showReconnected
              ? Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: const Color(0xFF00C48C),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.cloud_done_rounded,
                          color: Colors.white, size: 16),
                      SizedBox(width: 8),
                      Text(
                        'Back online — syncing changes...',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // Main content
        Expanded(child: widget.child),
      ],
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  final bool isOnline;
  const _OfflineBanner({required this.isOnline});

  @override
  Widget build(BuildContext context) {
    if (isOnline) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFF7A00), Color(0xFFFF3B3B)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            const Icon(Icons.cloud_off_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'You\'re offline — changes will sync when reconnected',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (firebaseReady) _PendingWritesIndicator(),
          ],
        ),
      ),
    );
  }
}

class _PendingWritesIndicator extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshotStats>(
      stream: _pendingCountStream(),
      builder: (context, snapshot) {
        final count = snapshot.data?.pending ?? 0;
        if (count == 0) return const SizedBox.shrink();

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count pending',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Stream<QuerySnapshotStats> _pendingCountStream() {
    // Listen to tpes collection for hasPendingWrites
    return FirebaseFirestore.instance
        .collection('tpes')
        .snapshots(includeMetadataChanges: true)
        .map((snap) {
      final pending =
          snap.docs.where((d) => d.metadata.hasPendingWrites).length;
      return QuerySnapshotStats(pending: pending);
    });
  }
}

class QuerySnapshotStats {
  final int pending;
  const QuerySnapshotStats({required this.pending});
}
