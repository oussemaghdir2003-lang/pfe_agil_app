import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../services/role_service.dart';
import '../widgets/logo_loader.dart';

class StationsScreen extends StatelessWidget {
  const StationsScreen({super.key});

  void _showStationDialog(
    BuildContext context, {
    String? existingId,
    String? currentName,
    String? currentLocation,
    double? currentLat,
    double? currentLng,
  }) {
    final isEdit = existingId != null;
    final nameController = TextEditingController(text: currentName ?? '');
    final locationController =
        TextEditingController(text: currentLocation ?? '');
    final latController =
        TextEditingController(text: currentLat != null && currentLat != 0 ? currentLat.toString() : '');
    final lngController =
        TextEditingController(text: currentLng != null && currentLng != 0 ? currentLng.toString() : '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return AlertDialog(
          contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isEdit ? Icons.edit_rounded : Icons.local_gas_station_rounded,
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
                      isEdit ? 'Edit Station' : 'Add Station',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isEdit ? 'Update station details' : 'Register a new station',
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
                TextFormField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Station Name',
                    hintText: 'e.g. AGIL Lac 1',
                    prefixIcon: Icon(Icons.business_rounded),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Please enter a station name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: locationController,
                  decoration: const InputDecoration(
                    labelText: 'Location',
                    hintText: 'e.g. Tunis, Avenue Habib Bourguiba',
                    prefixIcon: Icon(Icons.location_on_rounded),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Please enter a location';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: latController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Latitude',
                          hintText: 'e.g. 36.8065',
                          prefixIcon: Icon(Icons.my_location_rounded),
                        ),
                        validator: (v) {
                          if (v != null && v.trim().isNotEmpty) {
                            final val = double.tryParse(v.trim());
                            if (val == null || val < -90 || val > 90) {
                              return 'Invalid';
                            }
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: lngController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Longitude',
                          hintText: 'e.g. 10.1815',
                          prefixIcon: Icon(Icons.explore_rounded),
                        ),
                        validator: (v) {
                          if (v != null && v.trim().isNotEmpty) {
                            final val = double.tryParse(v.trim());
                            if (val == null || val < -180 || val > 180) {
                              return 'Invalid';
                            }
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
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

                      final db = FirebaseFirestore.instance;
                      final data = {
                        'name': nameController.text.trim(),
                        'location': locationController.text.trim(),
                        'latitude': double.tryParse(latController.text.trim()) ?? 0.0,
                        'longitude': double.tryParse(lngController.text.trim()) ?? 0.0,
                      };

                      if (isEdit) {
                        await db.collection('stations').doc(existingId).update(data);
                      } else {
                        await db.collection('stations').add(data);
                      }

                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isEdit
                              ? 'Station updated'
                              : '"${data['name']}" added'),
                        ),
                      );
                    },
                    icon: Icon(isEdit ? Icons.save_rounded : Icons.add_rounded, size: 18),
                    label: Text(isEdit ? 'Save Changes' : 'Add Station'),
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
        );
      },
    );
  }

  void _confirmDelete(BuildContext context, String docId, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Station'),
        content: Text(
            'Are you sure you want to delete "$name"?\nThis action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('stations')
                  .doc(docId)
                  .delete();
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('"$name" deleted')),
              );
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(
        child: Text(
            'Firebase not configured.\nConnect Firebase to see stations.',
            textAlign: TextAlign.center),
      );
    }

    final db = FirebaseFirestore.instance;

    return Scaffold(
      floatingActionButton: RoleService.instance.canManageStations
          ? FloatingActionButton.extended(
              onPressed: () => _showStationDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Add Station'),
            )
          : null,
      body: StreamBuilder<QuerySnapshot>(
        stream: db.collection('stations').orderBy('name').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: LogoLoader());
          }

          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.local_gas_station_outlined,
                      size: 64,
                      color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 16),
                  Text('No stations yet',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          )),
                  const SizedBox(height: 8),
                  const Text('Tap + to add your first station'),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data()! as Map<String, dynamic>;
              final name = data['name'] as String? ?? '';
              final location = data['location'] as String? ?? '';
              final lat = (data['latitude'] as num?)?.toDouble() ?? 0.0;
              final lng = (data['longitude'] as num?)?.toDouble() ?? 0.0;

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.local_gas_station,
                            color: Theme.of(context).colorScheme.primary,
                            size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                            if (location.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.location_on_outlined,
                                      size: 14,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      location,
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                        fontSize: 13,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (RoleService.instance.canManageStations)
                        PopupMenuButton<String>(
                          icon: Icon(Icons.more_vert,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                          onSelected: (action) {
                            if (action == 'edit') {
                              _showStationDialog(
                                context,
                                existingId: doc.id,
                                currentName: name,
                                currentLocation: location,
                                currentLat: lat,
                                currentLng: lng,
                              );
                            } else if (action == 'delete') {
                              _confirmDelete(context, doc.id, name);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 20),
                                  SizedBox(width: 8),
                                  Text('Edit'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline,
                                      size: 20, color: Colors.red),
                                  SizedBox(width: 8),
                                  Text('Delete',
                                      style: TextStyle(color: Colors.red)),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
