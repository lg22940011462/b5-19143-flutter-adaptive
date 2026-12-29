import 'dart:convert';
import 'dart:math';

import '../contract.dart';
import '../domain/models.dart';
import 'repository.dart';

/// Idempotency key, created once when the vehicle is checked in and stored
/// with the entry. Retries after timeouts and restarts reuse it.
String newIdempotencyKey() {
  final random = Random.secure();
  return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

final Expando<Future<void>> _inFlight = Expando<Future<void>>();

/// Sends pending entries in queue order and stops at the first failure.
/// Only one drain per store runs at a time. Never throws on network errors.
Future<void> drain(HarborRepository repository, HarborTransport transport) {
  final running = _inFlight[repository.store];
  if (running != null) return running;
  final future = _send(repository, transport).whenComplete(() {
    _inFlight[repository.store] = null;
  });
  return _inFlight[repository.store] = future;
}

Future<void> _send(HarborRepository repository, HarborTransport transport) async {
  repository.migrate();
  while (repository.snapshot.outbox.isNotEmpty) {
    final Boarding next = repository.snapshot.outbox.first;
    try {
      final response = await transport.send(
        'POST',
        '/boardings',
        headers: {'Idempotency-Key': next.key!, 'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode(next.toPayload()),
      );
      if (response.status != 200 && response.status != 201) return;
    } on Object {
      return;
    }
    repository.markSent(next.id);
  }
}
