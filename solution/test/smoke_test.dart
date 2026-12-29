import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tide_ferry/app.dart';
import 'package:tide_ferry/contract.dart';
import 'package:tide_ferry/ui/material.dart';

class _Store implements KeyValueStore {
  final Map<String, String> data = {};
  @override
  String? read(String key) => data[key];
  @override
  void write(String key, String value) => data[key] = value;
}

class _Transport implements HarborTransport {
  final List<String> bodies = [];
  @override
  Future<HarborResponse> send(String method, String path,
      {Map<String, String> headers = const {}, String? body}) async {
    bodies.add(body ?? '');
    return const HarborResponse(201);
  }
}

void main() {
  testWidgets('phone portrait: pick a sailing and board a vehicle', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final store = _Store()
      ..data[storeKey] = File('assets/store_v2.json').readAsStringSync();
    final transport = _Transport();

    await tester.pumpWidget(buildHarborApp(store: store, transport: transport));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sailing-S101')));
    await tester.pumpAndSettle();

    const input = {
      'plate-field': '琼Z·T0001',
      'length-field': '45',
      'height-field': '15',
      'weight-field': '1500',
    };
    for (final entry in input.entries) {
      await tester.ensureVisible(find.byKey(ValueKey(entry.key)));
      await tester.enterText(find.byKey(ValueKey(entry.key)), entry.value);
    }
    await tester.ensureVisible(find.byKey(const ValueKey('confirm-boarding')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-boarding')));
    await tester.pumpAndSettle();

    expect(transport.bodies, hasLength(1));
    expect(transport.bodies.single, contains('琼Z·T0001'));
    expect(find.text('已登记 琼Z·T0001'), findsOneWidget);
  });
}
