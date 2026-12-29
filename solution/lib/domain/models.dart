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

/// One vehicle on a sailing. [key] is set while the entry waits in the outbox.
class Boarding {
  const Boarding({
    required this.id,
    required this.sailingId,
    required this.plate,
    required this.lengthDm,
    required this.heightDm,
    required this.weightKg,
    required this.lane,
    required this.at,
    this.key,
  });

  factory Boarding.fromJson(Map<String, dynamic> json) => Boarding(
        id: json['id'] as String,
        sailingId: json['sailingId'] as String,
        plate: json['plate'] as String,
        lengthDm: (json['lengthDm'] as num).toInt(),
        heightDm: (json['heightDm'] as num).toInt(),
        weightKg: (json['weightKg'] as num).toInt(),
        lane: (json['lane'] as num).toInt(),
        at: json['at'] as String? ?? '',
        key: json['key'] as String?,
      );

  final String id;
  final String sailingId;
  final String plate;
  final int lengthDm;
  final int heightDm;
  final int weightKg;
  final int lane;
  final String at;
  final String? key;

  bool get pending => key != null;

  /// Body of `POST /boardings`.
  Map<String, Object> toPayload() => {
        'sailingId': sailingId,
        'plate': plate,
        'lengthDm': lengthDm,
        'heightDm': heightDm,
        'weightKg': weightKg,
        'lane': lane,
      };
}
