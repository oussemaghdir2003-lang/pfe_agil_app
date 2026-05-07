import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show firebaseReady;
import '../models/client_report.dart';
import '../models/station.dart';
import '../services/client_report_service.dart';
import '../widgets/client_report_card.dart';
import '../widgets/logo_loader.dart';

class AdminReportsScreen extends StatelessWidget {
  const AdminReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const Center(child: Text('Firebase not configured.'));
    }

    final db = FirebaseFirestore.instance;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('stations').snapshots(),
      builder: (context, stationSnapshot) {
        final stationMap = <String, Station>{
          for (final doc in stationSnapshot.data?.docs ?? [])
            doc.id: Station.fromMap(doc.data(), doc.id),
        };

        return StreamBuilder<List<ClientReport>>(
          stream: ClientReportService.instance.allReportsStream(),
          builder: (context, reportSnapshot) {
            if (stationSnapshot.connectionState == ConnectionState.waiting ||
                reportSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: LogoLoader());
            }

            final reports = reportSnapshot.data ?? const <ClientReport>[];
            if (reports.isEmpty) {
              return const Center(
                child: Text('No client reports found.'),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: reports.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final report = reports[index];
                final stationName =
                    stationMap[report.stationId]?.name ?? 'Unknown station';

                return ClientReportCard(
                  report: report,
                  stationName: stationName,
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) async {
                      final nextVisible = value == 'show';
                      await ClientReportService.instance.setVisibility(
                        report.id,
                        isVisible: nextVisible,
                      );
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: report.isVisible ? 'hide' : 'show',
                        child: Row(
                          children: [
                            Icon(
                              report.isVisible
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(report.isVisible ? 'Hide report' : 'Show report'),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
