import 'dart:convert';
import 'dart:math';

import '../contract.dart';
import 'store.dart';

/// Uploads vehicles that were checked in but not yet acknowledged.
class Outbox {
  Outbox(this.store, this.transport);

  final HarborStore store;
  final HarborTransport transport;
  final Random _random = Random();

  Future<void> flush() async {
    for (final vehicle in store.pending()) {
      final key = '${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(0x7fffffff)}';
      try {
        final response = await transport.send(
          'POST',
          '/boardings',
          headers: {'Idempotency-Key': key, 'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'sailingId': vehicle.sailingId,
            'plate': vehicle.plate,
            'lengthDm': vehicle.lengthDm,
            'heightDm': vehicle.heightDm,
            'weightKg': vehicle.weightKg,
            'lane': vehicle.lane,
          }),
        );
        if (response.status != 200 && response.status != 201) return;
      } on Object {
        return;
      }
      store.markSent(vehicle.id);
    }
  }
}
