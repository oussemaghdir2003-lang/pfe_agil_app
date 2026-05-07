import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import 'station_scorer.dart';

class StationNavigationService {
  StationNavigationService._();

  static final instance = StationNavigationService._();

  Future<ScoredStation> getNearestRecommendedStation() async {
    final position = await _getPosition();
    final stations = await StationScorer.score(
      userLat: position.latitude,
      userLng: position.longitude,
    );

    if (stations.isEmpty) {
      throw Exception('No nearby station with an active TPE was found.');
    }

    return stations.first;
  }

  Future<void> openDirectionsToNearestRecommendedStation() async {
    final position = await _getPosition();
    final stations = await StationScorer.score(
      userLat: position.latitude,
      userLng: position.longitude,
    );
    if (stations.isEmpty) {
      throw Exception('No nearby station with an active TPE was found.');
    }
    final station = stations.first;
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&origin=${position.latitude},${position.longitude}'
      '&destination=${station.latitude},${station.longitude}'
      '&travelmode=driving',
    );

    if (!await canLaunchUrl(url)) {
      throw Exception('Could not open directions on this device.');
    }

    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Future<Position> _getPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Location services are disabled.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission is required for navigation.');
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
  }
}
