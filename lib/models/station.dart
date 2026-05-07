class Station {
  final String id;
  final String name;
  final String location;
  final double latitude;
  final double longitude;

  const Station({
    required this.id,
    required this.name,
    required this.location,
    this.latitude = 0,
    this.longitude = 0,
  });

  factory Station.fromMap(Map<String, dynamic> map, String id) {
    return Station(
      id: id,
      name: map['name'] as String,
      location: map['location'] as String,
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
    };
  }
}
