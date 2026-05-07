import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/repair_workflow_service.dart';
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';
import 'qr_scanner_screen.dart';
import 'tpe_detail_screen.dart';

// ── Helpers ────────────────────────────────────────────────────────────

String _timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${dt.day}/${dt.month}/${dt.year}';
}

Color _statusColor(String status) {
  switch (status) {
    case 'Active':
      return const Color(0xFF00C48C);
    case 'In repair':
      return const Color(0xFFFF7A00);
    case 'Out of service':
      return const Color(0xFFFF3B3B);
    default:
      return Colors.grey;
  }
}

List<Color> _statusGradient(String status) {
  switch (status) {
    case 'Active':
      return const [Color(0xFFE6FBF3), Color(0xFFCCF7E8)];
    case 'In repair':
      return const [Color(0xFFFFF3E6), Color(0xFFFFE4C4)];
    case 'Out of service':
      return const [Color(0xFFFFEBEB), Color(0xFFFFD4D4)];
    default:
      return const [Color(0xFFF0F0F0), Color(0xFFE0E0E0)];
  }
}

IconData _statusIcon(String status) {
  switch (status) {
    case 'Active':
      return Icons.check_circle_rounded;
    case 'In repair':
      return Icons.build_rounded;
    case 'Out of service':
      return Icons.cancel_rounded;
    default:
      return Icons.help_rounded;
  }
}

const _statuses = ['Active', 'In repair', 'Out of service'];

class TpeListScreen extends StatefulWidget {
  const TpeListScreen({super.key});

  @override
  State<TpeListScreen> createState() => _TpeListScreenState();
}

class _TpeListScreenState extends State<TpeListScreen> {
  // Track previous statuses for highlight animation
  final Map<String, String> _prevStatuses = {};
  // Track IDs that recently changed
  final Set<String> _changedIds = {};

  // ── Filter state ────────────────────────────────────────────────────
  String _searchQuery = '';
  String? _filterStatus;
  String? _filterStationId;
  String? _filterRegion;
  bool _showFilters = false;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int get _activeFilterCount =>
      (_filterStatus != null ? 1 : 0) +
      (_filterStationId != null ? 1 : 0) +
      (_filterRegion != null ? 1 : 0);

  void _clearAllFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _filterStatus = null;
      _filterStationId = null;
      _filterRegion = null;
    });
  }

  // ── Show Add / Edit dialog ──────────────────────────────────────────
  void _showTpeDialog(
    BuildContext context, {
    String? existingId,
    String? currentStationId,
    String? currentStatus,
    String? currentTechnicianId,
  }) {
    final isEdit = existingId != null;
    final db = FirebaseFirestore.instance;
    final idController = TextEditingController(text: existingId ?? '');
    String? selectedStationId = currentStationId;
    String selectedStatus = currentStatus ?? 'Active';
    String? selectedTechnicianId = currentTechnicianId;
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => StreamBuilder<QuerySnapshot>(
        stream: db.collection('stations').snapshots(),
        builder: (context, snap) {
          final stations = snap.data?.docs ?? [];

          return StreamBuilder<QuerySnapshot>(
            stream: db.collection('technicians').snapshots(),
            builder: (context, techSnap) {
              final technicians = techSnap.data?.docs ?? [];
              final theme = Theme.of(context);

              return StatefulBuilder(
                builder: (ctx, setDialogState) => AlertDialog(
                  contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  title: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondary.withValues(
                            alpha: 0.1,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isEdit
                              ? Icons.edit_rounded
                              : Icons.point_of_sale_rounded,
                          color: theme.colorScheme.secondary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEdit ? 'Edit TPE' : 'Add New TPE',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              isEdit
                                  ? 'Update TPE information'
                                  : 'Register a new terminal',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  content: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 8),
                        // TPE ID + Scan button
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: idController,
                                enabled: !isEdit,
                                decoration: InputDecoration(
                                  labelText: 'TPE ID',
                                  hintText: 'Enter terminal ID',
                                  prefixIcon: const Icon(Icons.tag_rounded),
                                  filled: isEdit,
                                  fillColor: isEdit
                                      ? Colors.grey.shade100
                                      : null,
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Please enter TPE ID';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            if (!isEdit) ...[
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: IconButton.filled(
                                  onPressed: () async {
                                    final result = await Navigator.push<String>(
                                      ctx,
                                      MaterialPageRoute(
                                        builder: (_) => const QrScannerScreen(),
                                      ),
                                    );
                                    if (result == null || !ctx.mounted) return;

                                    // Check if TPE already exists
                                    final doc = await db
                                        .collection('tpes')
                                        .doc(result)
                                        .get();

                                    if (doc.exists) {
                                      if (!ctx.mounted) return;
                                      Navigator.pop(ctx);

                                      final tpeData =
                                          doc.data() as Map<String, dynamic>? ??
                                          {};
                                      final stationId =
                                          tpeData['stationId'] as String? ?? '';
                                      String stationName = 'Unknown station';
                                      if (stationId.isNotEmpty) {
                                        final stationDoc = await db
                                            .collection('stations')
                                            .doc(stationId)
                                            .get();
                                        if (stationDoc.exists) {
                                          stationName =
                                              (stationDoc.data()
                                                      as Map<
                                                        String,
                                                        dynamic
                                                      >)['name']
                                                  as String? ??
                                              'Unknown station';
                                        }
                                      }

                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'TPE already exists — opening details',
                                          ),
                                        ),
                                      );
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => TpeDetailScreen(
                                            tpeId: result,
                                            stationName: stationName,
                                          ),
                                        ),
                                      );
                                    } else {
                                      setDialogState(() {
                                        idController.text = result;
                                      });
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.qr_code_scanner_rounded,
                                    size: 24,
                                  ),
                                  tooltip: 'Scan QR Code',
                                  style: IconButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 18),
                        // Station dropdown
                        DropdownButtonFormField<String>(
                          value: selectedStationId,
                          decoration: const InputDecoration(
                            labelText: 'Station',
                            hintText: 'Select a station',
                            prefixIcon: Icon(Icons.local_gas_station_rounded),
                          ),
                          items: stations
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.id,
                                  child: Text(s['name'] as String),
                                ),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setDialogState(() => selectedStationId = val),
                          validator: (v) =>
                              v == null ? 'Please select a station' : null,
                        ),
                        const SizedBox(height: 18),
                        // Status dropdown
                        DropdownButtonFormField<String>(
                          value: selectedStatus,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                            prefixIcon: Icon(Icons.info_outline_rounded),
                          ),
                          items: _statuses
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Row(
                                    children: [
                                      Icon(
                                        _statusIcon(s),
                                        color: _statusColor(s),
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(s),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) => setDialogState(
                            () => selectedStatus = val ?? 'Active',
                          ),
                        ),
                        if (RoleService.instance.canEditTpe) ...[
                          const SizedBox(height: 18),
                          // Assign technician dropdown
                          DropdownButtonFormField<String>(
                            value: selectedTechnicianId,
                            decoration: const InputDecoration(
                              labelText: 'Assign Technician',
                              hintText: 'Optional',
                              prefixIcon: Icon(Icons.engineering_rounded),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: '',
                                child: Text(
                                  'None',
                                  style: TextStyle(fontStyle: FontStyle.italic),
                                ),
                              ),
                              ...technicians.map((t) {
                                final name =
                                    (t.data()! as Map<String, dynamic>)['name']
                                        as String? ??
                                    t.id;
                                return DropdownMenuItem(
                                  value: t.id,
                                  child: Text(name),
                                );
                              }),
                            ],
                            onChanged: (val) => setDialogState(
                              () => selectedTechnicianId = val,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  actions: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: () async {
                              if (!formKey.currentState!.validate()) return;

                              final tpeId = idController.text.trim();
                              final data = {
                                'stationId': selectedStationId,
                                'status': selectedStatus,
                                'technicianId':
                                    (selectedTechnicianId != null &&
                                        selectedTechnicianId!.isNotEmpty)
                                    ? selectedTechnicianId
                                    : '',
                                'updatedAt': FieldValue.serverTimestamp(),
                              };

                              if (isEdit) {
                                await db
                                    .collection('tpes')
                                    .doc(existingId)
                                    .update(data);
                              } else {
                                final existing = await db
                                    .collection('tpes')
                                    .doc(tpeId)
                                    .get();
                                if (existing.exists) {
                                  if (!ctx.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'TPE "$tpeId" already exists',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                await db
                                    .collection('tpes')
                                    .doc(tpeId)
                                    .set(data);
                              }

                              await RepairWorkflowService.instance
                                  .syncRepairWithTpe(
                                    tpeId: tpeId,
                                    status: selectedStatus,
                                    technicianId: selectedTechnicianId ?? '',
                                  );

                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isEdit
                                        ? 'TPE "$existingId" updated'
                                        : 'TPE "$tpeId" added',
                                  ),
                                ),
                              );
                            },
                            icon: Icon(
                              isEdit ? Icons.save_rounded : Icons.add_rounded,
                              size: 18,
                            ),
                            label: Text(isEdit ? 'Save Changes' : 'Add TPE'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  // ── Show Delete confirmation ────────────────────────────────────────
  void _confirmDelete(BuildContext context, String tpeId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete TPE'),
        content: Text(
          'Are you sure you want to delete "$tpeId"?\nThis action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('tpes')
                  .doc(tpeId)
                  .delete();
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('TPE "$tpeId" deleted')));
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(
        child: Text(
          'Firebase not configured.\nConnect Firebase to see TPE data.',
          textAlign: TextAlign.center,
        ),
      );
    }

    final db = FirebaseFirestore.instance;

    return Scaffold(
      floatingActionButton: RoleService.instance.canAddTpe
          ? FloatingActionButton.extended(
              onPressed: () => _showTpeDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Add TPE'),
            )
          : null,
      body: StreamBuilder<QuerySnapshot>(
        stream: db.collection('tpes').snapshots(),
        builder: (context, tpeSnapshot) {
          if (tpeSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: LogoLoader());
          }

          final tpeDocs = tpeSnapshot.data?.docs ?? [];

          return StreamBuilder<QuerySnapshot>(
            stream: db.collection('stations').snapshots(),
            builder: (context, stationSnapshot) {
              final stationDocs = stationSnapshot.data?.docs ?? [];
              final stationMap = <String, String>{};
              final stationLocationMap = <String, String>{};
              for (final doc in stationDocs) {
                final d = doc.data()! as Map<String, dynamic>;
                stationMap[doc.id] = d['name'] as String? ?? '';
                stationLocationMap[doc.id] = d['location'] as String? ?? '';
              }

              return StreamBuilder<QuerySnapshot>(
                stream: db.collection('technicians').snapshots(),
                builder: (context, techSnapshot) {
                  final techDocs = techSnapshot.data?.docs ?? [];
                  final techMap = <String, String>{};
                  for (final doc in techDocs) {
                    final d = doc.data()! as Map<String, dynamic>;
                    techMap[doc.id] = d['name'] as String? ?? '';
                  }

                  // Collect unique regions from stations
                  final regions =
                      stationLocationMap.values
                          .where((l) => l.isNotEmpty)
                          .toSet()
                          .toList()
                        ..sort();

                  // ── Apply filters ──────────────────────────────
                  var filteredDocs = tpeDocs.where((doc) {
                    final data = doc.data()! as Map<String, dynamic>;
                    final tpeId = doc.id;
                    final status = data['status'] as String? ?? '';
                    final stationId = data['stationId'] as String? ?? '';

                    // Search by TPE ID
                    if (_searchQuery.isNotEmpty &&
                        !tpeId.toLowerCase().contains(
                          _searchQuery.toLowerCase(),
                        )) {
                      return false;
                    }
                    // Status filter
                    if (_filterStatus != null && status != _filterStatus) {
                      return false;
                    }
                    // Station filter
                    if (_filterStationId != null &&
                        stationId != _filterStationId) {
                      return false;
                    }
                    // Region filter
                    if (_filterRegion != null &&
                        stationLocationMap[stationId] != _filterRegion) {
                      return false;
                    }
                    return true;
                  }).toList();

                  // Detect status changes for highlight
                  for (final doc in tpeDocs) {
                    final tpeId = doc.id;
                    final status =
                        (doc.data()! as Map<String, dynamic>)['status']
                            as String? ??
                        '';
                    final prev = _prevStatuses[tpeId];
                    if (prev != null && prev != status) {
                      _changedIds.add(tpeId);
                      Future.delayed(const Duration(seconds: 2), () {
                        if (mounted) setState(() => _changedIds.remove(tpeId));
                      });
                    }
                    _prevStatuses[tpeId] = status;
                  }

                  final theme = Theme.of(context);

                  return Column(
                    children: [
                      // ── Search bar + filter toggle ───────────────
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                onChanged: (v) =>
                                    setState(() => _searchQuery = v),
                                decoration: InputDecoration(
                                  hintText: 'Search by TPE ID...',
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    size: 22,
                                  ),
                                  suffixIcon: _searchQuery.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 20,
                                          ),
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() => _searchQuery = '');
                                          },
                                        )
                                      : null,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Badge(
                              isLabelVisible: _activeFilterCount > 0,
                              label: Text('$_activeFilterCount'),
                              child: IconButton.filledTonal(
                                onPressed: () => setState(
                                  () => _showFilters = !_showFilters,
                                ),
                                icon: Icon(
                                  _showFilters
                                      ? Icons.filter_list_off_rounded
                                      : Icons.filter_list_rounded,
                                  size: 22,
                                ),
                                tooltip: 'Filters',
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ── Filter panel ────────────────────────────
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        child: _showFilters
                            ? Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  0,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Status chips
                                    Text(
                                      'Status',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      children: _statuses.map((s) {
                                        final selected = _filterStatus == s;
                                        final c = _statusColor(s);
                                        return FilterChip(
                                          selected: selected,
                                          label: Text(s),
                                          avatar: Icon(
                                            _statusIcon(s),
                                            size: 16,
                                            color: selected ? Colors.white : c,
                                          ),
                                          selectedColor: c,
                                          checkmarkColor: Colors.white,
                                          labelStyle: TextStyle(
                                            color: selected ? Colors.white : c,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12,
                                          ),
                                          backgroundColor: c.withValues(
                                            alpha: 0.08,
                                          ),
                                          side: BorderSide(
                                            color: c.withValues(alpha: 0.3),
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                          ),
                                          onSelected: (_) => setState(
                                            () => _filterStatus = selected
                                                ? null
                                                : s,
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 10),
                                    // Station & Region dropdowns row
                                    Row(
                                      children: [
                                        Expanded(
                                          child: DropdownButtonFormField<String>(
                                            value: _filterStationId,
                                            isExpanded: true,
                                            decoration: InputDecoration(
                                              labelText: 'Station',
                                              isDense: true,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 10,
                                                  ),
                                              prefixIcon: const Icon(
                                                Icons.local_gas_station_rounded,
                                                size: 20,
                                              ),
                                              suffixIcon:
                                                  _filterStationId != null
                                                  ? IconButton(
                                                      icon: const Icon(
                                                        Icons.close_rounded,
                                                        size: 18,
                                                      ),
                                                      onPressed: () => setState(
                                                        () => _filterStationId =
                                                            null,
                                                      ),
                                                    )
                                                  : null,
                                            ),
                                            items: stationDocs.map((s) {
                                              return DropdownMenuItem(
                                                value: s.id,
                                                child: Text(
                                                  s['name'] as String,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: (val) => setState(
                                              () => _filterStationId = val,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: DropdownButtonFormField<String>(
                                            value: _filterRegion,
                                            isExpanded: true,
                                            decoration: InputDecoration(
                                              labelText: 'Region',
                                              isDense: true,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 10,
                                                  ),
                                              prefixIcon: const Icon(
                                                Icons.location_on_rounded,
                                                size: 20,
                                              ),
                                              suffixIcon: _filterRegion != null
                                                  ? IconButton(
                                                      icon: const Icon(
                                                        Icons.close_rounded,
                                                        size: 18,
                                                      ),
                                                      onPressed: () => setState(
                                                        () => _filterRegion =
                                                            null,
                                                      ),
                                                    )
                                                  : null,
                                            ),
                                            items: regions.map((r) {
                                              return DropdownMenuItem(
                                                value: r,
                                                child: Text(
                                                  r,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: (val) => setState(
                                              () => _filterRegion = val,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (_activeFilterCount > 0) ...[
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: _clearAllFilters,
                                          icon: const Icon(
                                            Icons.clear_all_rounded,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'Clear all filters',
                                          ),
                                          style: TextButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),

                      // ── Results count ────────────────────────────
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Row(
                          children: [
                            Text(
                              '${filteredDocs.length} of ${tpeDocs.length} TPEs',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (_activeFilterCount > 0 ||
                                _searchQuery.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.secondary.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'filtered',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.secondary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 4),

                      // ── TPE list ─────────────────────────────────
                      Expanded(
                        child: filteredDocs.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.search_off_rounded,
                                      size: 56,
                                      color: theme.colorScheme.outline,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      tpeDocs.isEmpty
                                          ? 'No TPEs found'
                                          : 'No TPEs match your filters',
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                    if (tpeDocs.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: _clearAllFilters,
                                        child: const Text('Clear filters'),
                                      ),
                                    ],
                                  ],
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  88,
                                ),
                                itemCount: filteredDocs.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final doc = filteredDocs[index];
                                  final data =
                                      doc.data()! as Map<String, dynamic>;
                                  final tpeId = doc.id;
                                  final status =
                                      data['status'] as String? ?? 'Unknown';
                                  final stationId =
                                      data['stationId'] as String? ?? '';
                                  final stationName =
                                      stationMap[stationId] ??
                                      'Unknown station';
                                  final technicianId =
                                      data['technicianId'] as String? ?? '';
                                  final technicianName = technicianId.isNotEmpty
                                      ? techMap[technicianId]
                                      : null;
                                  final color = _statusColor(status);
                                  final updatedAt =
                                      (data['updatedAt'] as Timestamp?)
                                          ?.toDate();
                                  final isHighlighted = _changedIds.contains(
                                    tpeId,
                                  );

                                  return _AnimatedTpeCard(
                                    key: ValueKey(tpeId),
                                    isHighlighted: isHighlighted,
                                    highlightColor: color,
                                    child: Card(
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => TpeDetailScreen(
                                                tpeId: tpeId,
                                                stationName: stationName,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Column(
                                          children: [
                                            // Main card content
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    16,
                                                    14,
                                                    8,
                                                    14,
                                                  ),
                                              child: Row(
                                                children: [
                                                  // Status icon in gradient container
                                                  Container(
                                                    width: 50,
                                                    height: 50,
                                                    decoration: BoxDecoration(
                                                      gradient: LinearGradient(
                                                        colors: _statusGradient(
                                                          status,
                                                        ),
                                                        begin:
                                                            Alignment.topLeft,
                                                        end: Alignment
                                                            .bottomRight,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            14,
                                                          ),
                                                    ),
                                                    child: Icon(
                                                      _statusIcon(status),
                                                      color: color,
                                                      size: 26,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 14),
                                                  // TPE info
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        // TPE ID row
                                                        Row(
                                                          children: [
                                                            Icon(
                                                              Icons.tag_rounded,
                                                              size: 15,
                                                              color:
                                                                  Theme.of(
                                                                        context,
                                                                      )
                                                                      .colorScheme
                                                                      .primary,
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              tpeId,
                                                              style: TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                fontSize: 15,
                                                                color: Theme.of(
                                                                  context,
                                                                ).colorScheme.primary,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                          height: 6,
                                                        ),
                                                        // Station row
                                                        Row(
                                                          children: [
                                                            Icon(
                                                              Icons
                                                                  .local_gas_station_rounded,
                                                              size: 14,
                                                              color: Theme.of(context)
                                                                  .colorScheme
                                                                  .onSurfaceVariant,
                                                            ),
                                                            const SizedBox(
                                                              width: 5,
                                                            ),
                                                            Flexible(
                                                              child: Text(
                                                                stationName,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style: TextStyle(
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.onSurfaceVariant,
                                                                  fontSize: 13,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w500,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        // Assigned technician
                                                        if (technicianName !=
                                                            null) ...[
                                                          const SizedBox(
                                                            height: 4,
                                                          ),
                                                          Row(
                                                            children: [
                                                              Icon(
                                                                Icons
                                                                    .engineering_rounded,
                                                                size: 14,
                                                                color:
                                                                    const Color(
                                                                      0xFFFF7A00,
                                                                    ),
                                                              ),
                                                              const SizedBox(
                                                                width: 5,
                                                              ),
                                                              Flexible(
                                                                child: Text(
                                                                  technicianName,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: TextStyle(
                                                                    color: Theme.of(
                                                                      context,
                                                                    ).colorScheme.onSurfaceVariant,
                                                                    fontSize:
                                                                        12,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w500,
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ],
                                                        // Last updated
                                                        if (updatedAt !=
                                                            null) ...[
                                                          const SizedBox(
                                                            height: 4,
                                                          ),
                                                          Row(
                                                            children: [
                                                              Icon(
                                                                Icons
                                                                    .access_time_rounded,
                                                                size: 12,
                                                                color:
                                                                    Theme.of(
                                                                          context,
                                                                        )
                                                                        .colorScheme
                                                                        .onSurfaceVariant
                                                                        .withValues(
                                                                          alpha:
                                                                              0.6,
                                                                        ),
                                                              ),
                                                              const SizedBox(
                                                                width: 4,
                                                              ),
                                                              Text(
                                                                _timeAgo(
                                                                  updatedAt,
                                                                ),
                                                                style: TextStyle(
                                                                  color:
                                                                      Theme.of(
                                                                        context,
                                                                      ).colorScheme.onSurfaceVariant.withValues(
                                                                        alpha:
                                                                            0.6,
                                                                      ),
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w400,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  // Status badge
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 12,
                                                          vertical: 6,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: color.withValues(
                                                        alpha: 0.12,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            20,
                                                          ),
                                                      border: Border.all(
                                                        color: color.withValues(
                                                          alpha: 0.3,
                                                        ),
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Container(
                                                          width: 7,
                                                          height: 7,
                                                          decoration:
                                                              BoxDecoration(
                                                                color: color,
                                                                shape: BoxShape
                                                                    .circle,
                                                              ),
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        Text(
                                                          status,
                                                          style: TextStyle(
                                                            color: color,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontSize: 11,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  // Edit & Delete buttons
                                                  if (RoleService
                                                          .instance
                                                          .canEditTpe ||
                                                      RoleService
                                                          .instance
                                                          .canDeleteTpe)
                                                    PopupMenuButton<String>(
                                                      icon: Icon(
                                                        Icons.more_vert_rounded,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurfaceVariant,
                                                      ),
                                                      onSelected: (action) {
                                                        if (action == 'edit') {
                                                          _showTpeDialog(
                                                            context,
                                                            existingId: tpeId,
                                                            currentStationId:
                                                                stationId,
                                                            currentStatus:
                                                                status,
                                                            currentTechnicianId:
                                                                data['technicianId']
                                                                    as String?,
                                                          );
                                                        } else if (action ==
                                                            'delete') {
                                                          _confirmDelete(
                                                            context,
                                                            tpeId,
                                                          );
                                                        }
                                                      },
                                                      itemBuilder: (_) => [
                                                        if (RoleService
                                                            .instance
                                                            .canEditTpe)
                                                          const PopupMenuItem(
                                                            value: 'edit',
                                                            child: Row(
                                                              children: [
                                                                Icon(
                                                                  Icons
                                                                      .edit_rounded,
                                                                  size: 20,
                                                                ),
                                                                SizedBox(
                                                                  width: 8,
                                                                ),
                                                                Text('Edit'),
                                                              ],
                                                            ),
                                                          ),
                                                        if (RoleService
                                                            .instance
                                                            .canDeleteTpe)
                                                          const PopupMenuItem(
                                                            value: 'delete',
                                                            child: Row(
                                                              children: [
                                                                Icon(
                                                                  Icons
                                                                      .delete_rounded,
                                                                  size: 20,
                                                                  color: Colors
                                                                      .red,
                                                                ),
                                                                SizedBox(
                                                                  width: 8,
                                                                ),
                                                                Text(
                                                                  'Delete',
                                                                  style: TextStyle(
                                                                    color: Colors
                                                                        .red,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                ],
                                              ),
                                            ),
                                            // Bottom accent bar
                                            Container(
                                              height: 3,
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    color.withValues(
                                                      alpha: 0.7,
                                                    ),
                                                    color.withValues(
                                                      alpha: 0.1,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

// ── Animated highlight wrapper ──────────────────────────────────────────
class _AnimatedTpeCard extends StatefulWidget {
  final bool isHighlighted;
  final Color highlightColor;
  final Widget child;

  const _AnimatedTpeCard({
    super.key,
    required this.isHighlighted,
    required this.highlightColor,
    required this.child,
  });

  @override
  State<_AnimatedTpeCard> createState() => _AnimatedTpeCardState();
}

class _AnimatedTpeCardState extends State<_AnimatedTpeCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    if (widget.isHighlighted) _controller.forward();
  }

  @override
  void didUpdateWidget(covariant _AnimatedTpeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isHighlighted && !oldWidget.isHighlighted) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: _animation.value > 0
                ? [
                    BoxShadow(
                      color: widget.highlightColor.withValues(
                        alpha: 0.35 * (1 - _animation.value),
                      ),
                      blurRadius: 16 * (1 - _animation.value),
                      spreadRadius: 2 * (1 - _animation.value),
                    ),
                  ]
                : null,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
