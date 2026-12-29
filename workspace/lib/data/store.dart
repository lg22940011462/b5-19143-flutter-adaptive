import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../contract.dart';
import '../domain/vehicle.dart';

/// Reads and writes the v2 document.
class HarborStore {
  HarborStore(this.kv);

  final KeyValueStore kv;

  /// Bumped after every write.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  bool get hasData => kv.read(storeKey) != null;

  Map<String, dynamic> _read() =>
      jsonDecode(kv.read(storeKey) ?? '{}') as Map<String, dynamic>;

  void _write(Map<String, dynamic> json) {
    kv.write(storeKey, jsonEncode(json));
    revision.value++;
  }

  void seed(String json) {
    kv.write(storeKey, json);
    revision.value++;
  }

  Iterable<Map<String, dynamic>> _maps(String field) =>
      (_read()[field] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();

  List<Sailing> sailings() => _maps('sailings').map(Sailing.fromJson).toList();

  List<Vehicle> pending() => _maps('outbox').map(Vehicle.fromJson).toList();

  List<Vehicle> onBoard(String sailingId) => [
        ...pending(),
        ..._maps('history').map(Vehicle.fromJson),
      ].where((v) => v.sailingId == sailingId).toList();

  void enqueue(Vehicle vehicle) {
    final json = _read();
    (json['outbox'] as List<dynamic>).add(vehicle.toJson());
    _write(json);
  }

  void markSent(String id) {
    final json = _read();
    final outbox = json['outbox'] as List<dynamic>;
    final index = outbox.indexWhere((e) => (e as Map<String, dynamic>)['id'] == id);
    if (index < 0) return;
    (json['history'] as List<dynamic>).add(outbox.removeAt(index));
    _write(json);
  }
}
