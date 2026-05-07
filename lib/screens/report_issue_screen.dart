import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../models/station.dart';
import '../services/client_report_service.dart';
import 'qr_scanner_screen.dart';

enum _ReportFlowType { tpe, station }

class ReportIssueScreen extends StatefulWidget {
  const ReportIssueScreen({super.key});

  @override
  State<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

class _ReportIssueScreenState extends State<ReportIssueScreen> {
  static const _tpeIssues = [
    'Card rejected',
    'Machine not working',
    'Payment failed',
    'Other',
  ];

  static const _stationIssues = [
    'No fuel',
    'No oil',
    'Service unavailable',
    'Other',
  ];

  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _db = FirebaseFirestore.instance;

  _ReportFlowType? _selectedType;
  String? _selectedIssueType;
  String? _selectedTpeId;
  String? _selectedStationId;
  String? _selectedStationName;
  bool _submitting = false;
  bool _findingNearest = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _scanTpeQr() async {
    final rawValue = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerScreen()),
    );

    if (!mounted || rawValue == null || rawValue.trim().isEmpty) return;

    final tpeId = _extractTpeId(rawValue);
    if (tpeId == null) {
      _showMessage('The scanned QR code does not contain a valid TPE ID.');
      return;
    }

    final tpeDoc = await _db.collection('tpes').doc(tpeId).get();
    if (!tpeDoc.exists) {
      _showMessage('No TPE was found for "$tpeId".');
      return;
    }

    final stationId = tpeDoc.data()?['stationId'] as String? ?? '';
    if (stationId.isEmpty) {
      _showMessage('This TPE is not linked to a station yet.');
      return;
    }

    final stationDoc = await _db.collection('stations').doc(stationId).get();
    final stationName =
        stationDoc.data()?['name'] as String? ?? 'Unknown station';

    setState(() {
      _selectedTpeId = tpeId;
      _selectedStationId = stationId;
      _selectedStationName = stationName;
    });
  }

  Future<void> _detectNearestStation(List<Station> stations) async {
    setState(() => _findingNearest = true);

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Location services are disabled.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is required to detect a station.');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      Station? nearestStation;
      double? nearestDistance;

      for (final station in stations) {
        if (station.latitude == 0 && station.longitude == 0) continue;

        final distanceMeters = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          station.latitude,
          station.longitude,
        );

        if (nearestDistance == null || distanceMeters < nearestDistance) {
          nearestDistance = distanceMeters;
          nearestStation = station;
        }
      }

      if (nearestStation == null) {
        throw Exception('No station with location data is available.');
      }

      setState(() {
        _selectedStationId = nearestStation!.id;
        _selectedStationName = nearestStation.name;
      });
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _findingNearest = false);
      }
    }
  }

  Future<void> _submit() async {
    if (_selectedType == null || _selectedIssueType == null) {
      _showMessage('Please complete the report form.');
      return;
    }

    if (_selectedType == _ReportFlowType.tpe && _selectedTpeId == null) {
      _showMessage('Scan the TPE QR code before sending the report.');
      return;
    }

    if (_selectedType == _ReportFlowType.station && _selectedStationId == null) {
      _showMessage('Please choose a station or detect the nearest one.');
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);

    try {
      if (_selectedType == _ReportFlowType.tpe) {
        await ClientReportService.instance.createTpeReport(
          tpeId: _selectedTpeId!,
          issueType: _selectedIssueType!,
          description: _descriptionController.text,
        );
      } else {
        await ClientReportService.instance.createStationReport(
          stationId: _selectedStationId!,
          issueType: _selectedIssueType!,
          description: _descriptionController.text,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your report has been submitted successfully.'),
          backgroundColor: Color(0xFF00C48C),
        ),
      );
      Navigator.pop(context);
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String? _extractTpeId(String rawValue) {
    final value = rawValue.trim();
    final upperValue = value.toUpperCase();
    final regex = RegExp(r'TPE-\d+', caseSensitive: false);
    final match = regex.firstMatch(upperValue);
    if (match != null) {
      return match.group(0)?.toUpperCase();
    }

    if (upperValue.startsWith('TPE-')) {
      return upperValue;
    }

    return null;
  }

  void _selectType(_ReportFlowType type) {
    setState(() {
      _selectedType = type;
      _selectedIssueType = null;
      _selectedTpeId = null;
      _selectedStationId = null;
      _selectedStationName = null;
      _descriptionController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final issueOptions =
        _selectedType == _ReportFlowType.station ? _stationIssues : _tpeIssues;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Report a Problem'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db.collection('stations').orderBy('name').snapshots(),
        builder: (context, snapshot) {
          final stations = snapshot.data?.docs
                  .map((doc) => Station.fromMap(doc.data(), doc.id))
                  .toList() ??
              const <Station>[];

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                _IntroCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'What do you want to report?',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _TypeOptionCard(
                              title: 'TPE Problem',
                              icon: Icons.point_of_sale_rounded,
                              selected: _selectedType == _ReportFlowType.tpe,
                              onTap: () => _selectType(_ReportFlowType.tpe),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _TypeOptionCard(
                              title: 'Station Problem',
                              icon: Icons.local_gas_station_rounded,
                              selected: _selectedType == _ReportFlowType.station,
                              onTap: () => _selectType(_ReportFlowType.station),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (_selectedType == _ReportFlowType.tpe) ...[
                  _SectionCard(
                    title: '1. Scan the TPE QR code',
                    subtitle: 'The TPE ID is captured automatically.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _scanTpeQr,
                            icon: const Icon(Icons.qr_code_scanner_rounded),
                            label: Text(
                              _selectedTpeId == null
                                  ? 'Scan QR Code'
                                  : 'Scan Again',
                            ),
                          ),
                        ),
                        if (_selectedTpeId != null) ...[
                          const SizedBox(height: 12),
                          _SelectionSummary(
                            icon: Icons.point_of_sale_rounded,
                            title: _selectedTpeId!,
                            subtitle: _selectedStationName ?? 'Unknown station',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                if (_selectedType == _ReportFlowType.station) ...[
                  _SectionCard(
                    title: '1. Choose a station',
                    subtitle: 'Pick a station manually or detect the nearest one.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _findingNearest
                                ? null
                                : () => _detectNearestStation(stations),
                            icon: _findingNearest
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.near_me_rounded),
                            label: Text(
                              _findingNearest
                                  ? 'Detecting nearest station...'
                                  : 'Use Nearest Station',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedStationId,
                          decoration: const InputDecoration(
                            labelText: 'Station',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                          items: stations
                              .map(
                                (station) => DropdownMenuItem(
                                  value: station.id,
                                  child: Text(station.name),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            final matches = stations
                                .where((item) => item.id == value)
                                .toList();
                            final station =
                                matches.isEmpty ? null : matches.first;
                            setState(() {
                              _selectedStationId = value;
                              _selectedStationName = station?.name;
                            });
                          },
                        ),
                        if (_selectedStationName != null) ...[
                          const SizedBox(height: 12),
                          _SelectionSummary(
                            icon: Icons.local_gas_station_rounded,
                            title: _selectedStationName!,
                            subtitle: 'Selected station',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                if (_selectedType != null) ...[
                  _SectionCard(
                    title: '2. Describe the issue',
                    subtitle: 'Choose the problem type and add details if needed.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: issueOptions
                              .map(
                                (option) => ChoiceChip(
                                  label: Text(option),
                                  selected: _selectedIssueType == option,
                                  onSelected: (_) {
                                    setState(() => _selectedIssueType = option);
                                  },
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Optional description',
                            hintText: 'Add more details to help the team.',
                            alignLabelWithHint: true,
                            prefixIcon: Padding(
                              padding: EdgeInsets.only(bottom: 64),
                              child: Icon(Icons.notes_rounded),
                            ),
                          ),
                          validator: (value) {
                            if (value != null && value.trim().length > 300) {
                              return 'Description must stay under 300 characters.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(
                        _submitting ? 'Submitting...' : 'Submit Report',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A1F44), Color(0xFF1A3A6B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: child,
      ),
    );
  }
}

class _TypeOptionCard extends StatelessWidget {
  const _TypeOptionCard({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? Colors.white.withValues(alpha: 0.16)
          : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Column(
            children: [
              Icon(icon, color: Colors.white, size: 28),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _SelectionSummary extends StatelessWidget {
  const _SelectionSummary({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
