// Upload queue against a real dart:io server, without widgets.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tide_ferry/app.dart';
import 'package:tide_ferry/contract.dart';

import 'harness.dart' show Store, record, seed;
import 'mock_harbor.dart';

class IoTransport implements HarborTransport {
  IoTransport(this.baseUrl);

  final String baseUrl;
  final HttpClient client = HttpClient();

  @override
  Future<HarborResponse> send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    String? body,
  }) async {
    final request = await client.openUrl(method, Uri.parse('$baseUrl$path'));
    headers.forEach(request.headers.set);
    if (body != null) request.add(utf8.encode(body));
    final response = await request.close();
    return HarborResponse(response.statusCode, await utf8.decodeStream(response));
  }
}

const List<String> plates = ['琼Z·N0001', '琼Z·N0002', '琼Z·N0003'];

Store queued() => Store.seeded(seed(outbox: [
      for (var i = 0; i < plates.length; i++) record('Q000${i + 1}', 'S101', plates[i], lane: 2),
    ]));

void main() {
  HttpOverrides.global = null;

  late MockHarbor harbor;
  late IoTransport transport;

  setUp(() async {
    harbor = await MockHarbor.start();
    transport = IoTransport(harbor.baseUrl);
  });

  tearDown(() async {
    transport.client.close(force: true);
    await harbor.close();
  });

  Future<void> fault(Map<String, List<int>> faults) =>
      transport.send('POST', '/_fault', body: jsonEncode(faults));

  String describe(String steps, List<Object?> actual) =>
      'VERIFY|viewport: none (dart:io)\nsteps: $steps\nexpected: ledger $plates once each, in order'
      '\nactual: $actual\nledger: ${actual.join(', ')}|END';

  Future<List<Object?>> ledger() async {
    final response = await transport.send('GET', '/_ledger');
    final rows = (jsonDecode(response.body) as List<dynamic>).cast<Map<String, dynamic>>();
    return [for (final row in rows) row['plate']];
  }

  /// Each attempt is a fresh process: new store object, same contents.
  Future<Store> drainUntilEmpty(Store store) async {
    for (var attempt = 0; attempt < 8; attempt++) {
      store = store.clone();
      await drainOutbox(store: store, transport: transport);
      if ((store.document['outbox'] as List<dynamic>).isEmpty) break;
    }
    return store;
  }

  Future<void> expectExactlyOnce(Store store, String steps) async {
    final actual = await ledger();
    expect(actual.join('|'), plates.join('|'), reason: describe(steps, actual));
    expect(store.document['outbox'], isEmpty, reason: describe(steps, actual));
  }

  test('[http-lost-response] timeouts after the server accepted', () async {
    await fault({'timeout': [1, 2]});
    final store = await drainUntilEmpty(queued());
    await expectExactlyOnce(store, 'fault timeout [1,2] → drain until empty');
  });

  test('[http-503-order] 503 keeps queue order', () async {
    await fault({'503': [1, 3]});
    final store = await drainUntilEmpty(queued());
    await expectExactlyOnce(store, 'fault 503 [1,3] → drain until empty');
  });

  test('[http-concurrent-drain] two drains at once', () async {
    final store = queued();
    await Future.wait([
      drainOutbox(store: store, transport: transport),
      drainOutbox(store: store, transport: transport),
    ]);
    await drainOutbox(store: store, transport: transport);
    await expectExactlyOnce(store, 'two concurrent drains → drain again');
  });
}
