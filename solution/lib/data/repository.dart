import 'dart:convert';

import '../contract.dart';
import '../domain/models.dart';
import 'migration.dart';

class Snapshot {
  Snapshot(Map<String, dynamic> json)
      : sailings = [for (final s in _maps(json['sailings'])) Sailing.fromJson(s)],
        history = [for (final b in _maps(json['history'])) Boarding.fromJson(b)],
        outbox = [for (final b in _maps(json['outbox'])) Boarding.fromJson(b)];

  Snapshot.empty()
      : sailings = const [],
        history = const [],
        outbox = const [];

  final List<Sailing> sailings;
  final List<Boarding> history;
  final List<Boarding> outbox;

  /// Pending entries first, then history. Both count towards lane occupancy.
  List<Boarding> onBoard(String sailingId) => [
        for (final b in outbox)
          if (b.sailingId == sailingId) b,
        for (final b in history)
          if (b.sailingId == sailingId) b,
      ];

  static Iterable<Map<String, dynamic>> _maps(Object? list) =>
      (list as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();
}

/// The only reader and writer of the store document. Each change is a
/// synchronous read-modify-write, so concurrent callers cannot lose entries.
class HarborRepository {
  HarborRepository(this.store);

  final KeyValueStore store;
  String? _raw;
  Snapshot _cache = Snapshot.empty();

  bool get hasData => store.read(storeKey) != null;

  void seed(String json) {
    if (!hasData) store.write(storeKey, json);
    migrate();
  }

  /// Upgrades a stored v2 document in place.
  void migrate() {
    final raw = store.read(storeKey);
    if (raw == null) return;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    if (json['schema'] != 3) {
      store.write(storeKey, jsonEncode(migrateStore(json)));
    }
  }

  Snapshot get snapshot {
    final raw = store.read(storeKey);
    if (raw != null && raw != _raw) {
      _cache = Snapshot(migrateStore(jsonDecode(raw) as Map<String, dynamic>));
      _raw = raw;
    }
    return _cache;
  }

  void enqueue(Boarding boarding) {
    _update((json) {
      (json['outbox'] as List<dynamic>).add({
        'id': boarding.id,
        'key': boarding.key,
        ...boarding.toPayload(),
        'at': boarding.at,
      });
    });
  }

  /// Moves an acknowledged entry from the outbox to the history.
  void markSent(String id) {
    _update((json) {
      final outbox = json['outbox'] as List<dynamic>;
      final index = outbox.indexWhere((e) => (e as Map<String, dynamic>)['id'] == id);
      if (index < 0) return;
      final entry = Map<String, dynamic>.of(outbox.removeAt(index) as Map<String, dynamic>)
        ..remove('key');
      (json['history'] as List<dynamic>).add(entry);
    });
  }

  void _update(void Function(Map<String, dynamic> json) change) {
    final json = migrateStore(jsonDecode(store.read(storeKey)!) as Map<String, dynamic>);
    change(json);
    store.write(storeKey, jsonEncode(json));
  }
}
