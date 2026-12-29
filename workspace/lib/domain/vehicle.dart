class Sailing {
  const Sailing({required this.id, required this.title, required this.departure});

  factory Sailing.fromJson(Map<String, dynamic> json) => Sailing(
        id: json['id'] as String,
        title: json['title'] as String,
        departure: json['departure'] as String,
      );

  final String id;
  final String title;
  final String departure;
}

class Vehicle {
  const Vehicle({
    required this.id,
    required this.sailingId,
    required this.plate,
    required this.lengthM,
    required this.heightDm,
    required this.weightKg,
    required this.lane,
    required this.at,
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) => Vehicle(
        id: json['id'] as String,
        sailingId: json['sailingId'] as String,
        plate: json['plate'] as String,
        lengthM: (json['lengthM'] as num).toDouble(),
        heightDm: (json['heightDm'] as num).toInt(),
        weightKg: (json['weightKg'] as num).toInt(),
        lane: (json['lane'] as num).toInt(),
        at: json['at'] as String? ?? '',
      );

  final String id;
  final String sailingId;
  final String plate;
  final double lengthM;
  final int heightDm;
  final int weightKg;
  final int lane;
  final String at;

  int get lengthDm => (lengthM * 10).round();

  Map<String, Object> toJson() => {
        'id': id,
        'sailingId': sailingId,
        'plate': plate,
        'lengthM': lengthM,
        'heightDm': heightDm,
        'weightKg': weightKg,
        'lane': lane,
        'at': at,
      };
}
