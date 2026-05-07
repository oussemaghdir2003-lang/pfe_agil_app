class Technician {
  final String id;
  final String name;

  const Technician({
    required this.id,
    required this.name,
  });

  factory Technician.fromMap(Map<String, dynamic> map, String id) {
    return Technician(
      id: id,
      name: map['name'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
    };
  }
}
