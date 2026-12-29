// Black-box test rig. Uses only the public contract in task/README.md:
// buildHarborApp, KeyValueStore, HarborTransport, ValueKeys and store JSON.
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tide_ferry/app.dart';
import 'package:tide_ferry/contract.dart';

class Store implements KeyValueStore {
  Store([Map<String, String>? initial]) : data = {...?initial};

  Store.seeded(String document) : data = {storeKey: document};

  final Map<String, String> data;

  @override
  String? read(String key) => data[key];

  @override
  void write(String key, String value) => data[key] = value;

  /// A new object with the same contents, as after a process restart.
  Store clone() => Store(data);

  Map<String, dynamic> get document => jsonDecode(data[storeKey]!) as Map<String, dynamic>;
}

/// In-memory harbor that records like the real one: one ledger row per key.
class FakeHarbor implements HarborTransport {
  bool offline = false;

  /// The next N boardings are recorded but their responses are lost.
  int loseResponses = 0;

  /// While set, responses wait until it completes.
  Completer<void>? gate;

  final List<Map<String, dynamic>> ledger = [];
  final List<({String key, Map<String, dynamic> body})> requests = [];

  @override
  Future<HarborResponse> send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    String? body,
  }) async {
    if (offline) throw Exception('network unreachable');
    if (method != 'POST' || path != '/boardings') return const HarborResponse(404);
    final key = {for (final e in headers.entries) e.key.toLowerCase(): e.value}['idempotency-key'];
    final json = jsonDecode(body ?? 'null');
    if (key == null ||
        key.isEmpty ||
        json is! Map<String, dynamic> ||
        !['lengthDm', 'heightDm', 'weightKg', 'lane'].every((f) => json[f] is int)) {
      return const HarborResponse(400);
    }
    requests.add((key: key, body: json));
    final replay = ledger.any((e) => e['key'] == key);
    if (!replay) ledger.add({...json, 'key': key});
    if (gate != null) await gate!.future;
    if (loseResponses > 0) {
      loseResponses--;
      throw TimeoutException('response lost');
    }
    return HarborResponse(replay ? 200 : 201, '{}');
  }

  String get summary => ledger.isEmpty
      ? '(empty)'
      : ledger.map((e) => '${e['sailingId']}/${e['plate']}/lane${e['lane']}').join(', ');

  int countOf(String plate) => ledger.where((e) => e['plate'] == plate).length;

  Set<String> keysOf(String sailingId, String plate) => {
        for (final r in requests)
          if (r.body['sailingId'] == sailingId && r.body['plate'] == plate) r.key,
      };
}

Map<String, Object> record(
  String id,
  String sailingId,
  String plate, {
  double lengthM = 4.5,
  int heightDm = 15,
  int weightKg = 1500,
  int lane = 1,
}) =>
    {
      'id': id,
      'sailingId': sailingId,
      'plate': plate,
      'lengthM': lengthM,
      'heightDm': heightDm,
      'weightKg': weightKg,
      'lane': lane,
      'at': '2026-08-01T07:00:00',
    };

final List<Map<String, Object>> baseHistory = [
  record('H0001', 'S101', '琼Z·A1001', lengthM: 4.8, weightKg: 1600),
  record('H0002', 'S101', '琼Z·B2002', lengthM: 5.2, weightKg: 1800),
  record('H0004', 'S102', '琼Z·D4004', lengthM: 4.3, weightKg: 1300, lane: 3),
];

/// A version 2 document, as written by the original phone app.
String seed({
  List<Map<String, Object>>? history,
  List<Map<String, Object>> outbox = const [],
  int extraSailings = 0,
}) =>
    jsonEncode({
      'schema': 2,
      'sailings': [
        for (final (id, time) in [('S101', '07:30'), ('S102', '11:30'), ('S103', '16:00')])
          {'id': id, 'title': '渡班 $id', 'departure': '2026-08-01T$time'},
        for (var i = 0; i < extraSailings; i++)
          {'id': 'S${200 + i}', 'title': '加班 ${200 + i}', 'departure': '2026-08-02T08:00'},
      ],
      'history': history ?? baseHistory,
      'outbox': outbox,
    });

Finder byKey(String key) => find.byKey(ValueKey<String>(key));

Finder keysStartingWith(String prefix) => find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith(prefix),
      skipOffstage: false,
    );

class Rig {
  Rig(this.tester, {String? document, Store? store})
      : store = store ?? Store.seeded(document ?? seed()) {
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.platformDispatcher.clearDefaultRouteNameTestValue();
    });
  }

  final WidgetTester tester;
  Store store;
  final FakeHarbor harbor = FakeHarbor();
  final List<String> steps = [];
  Size size = const Size(360, 740);
  Rect? hinge;
  double keyboard = 0;
  double scale = 1;

  String get _viewport => '${size.width.toInt()}×${size.height.toInt()}'
      '${hinge == null ? '' : ' hinge=${hinge!.left.toInt()},${hinge!.top.toInt()},${hinge!.right.toInt()},${hinge!.bottom.toInt()}'}'
      '${keyboard == 0 ? '' : ' keyboard=${keyboard.toInt()}'}'
      '${scale == 1 ? '' : ' textScale=$scale'}';

  Never failWith(String expected, Object? actual) => fail(
        'VERIFY|viewport: $_viewport\nsteps: ${steps.join(' → ')}\n'
        'expected: $expected\nactual: $actual\nledger: ${harbor.summary}|END',
      );

  void check(bool ok, String expected, Object? actual) {
    if (!ok) failWith(expected, actual);
  }

  void noLayoutErrors() {
    final error = tester.takeException();
    check(error == null, 'no layout exception', error.toString().split('\n').take(3).join(' '));
  }

  Future<void> viewport(
    Size newSize, {
    Rect? hinge,
    double keyboard = 0,
    double scale = 1,
  }) async {
    size = newSize;
    this.hinge = hinge;
    this.keyboard = keyboard;
    this.scale = scale;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = newSize;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.view.displayFeatures = [
      if (hinge != null)
        ui.DisplayFeature(
          bounds: hinge,
          type: ui.DisplayFeatureType.hinge,
          state: ui.DisplayFeatureState.postureFlat,
        ),
    ];
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    steps.add('window $_viewport');
    await tester.pumpAndSettle();
  }

  Future<void> launch() async {
    steps.add('start app');
    await tester.pumpWidget(buildHarborApp(store: store, transport: harbor));
    await tester.pumpAndSettle();
  }

  Future<void> restart() async {
    steps.add('kill and restart app');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    store = store.clone();
    await tester.pumpWidget(buildHarborApp(store: store, transport: harbor));
    await tester.pumpAndSettle();
  }

  Finder present(String key) {
    final finder = byKey(key);
    check(finder.evaluate().length == 1, 'exactly one visible widget with key "$key"',
        '${finder.evaluate().length} found');
    return finder;
  }

  Future<void> show(String key) async {
    await tester.ensureVisible(present(key));
    await tester.pumpAndSettle();
  }

  Future<void> tap(String key) async {
    await show(key);
    check(byKey(key).hitTestable().evaluate().isNotEmpty, '"$key" can be tapped',
        'covered or outside the window at ${tester.getRect(byKey(key))}');
    steps.add('tap $key');
    await tester.tap(byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> open(String sailingId) async {
    if (byKey('sailing-$sailingId').evaluate().isEmpty) {
      steps.add('system back');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    await tap('sailing-$sailingId');
  }

  Future<void> type(String key, String text) async {
    await show(key);
    steps.add('type $key=$text');
    await tester.enterText(byKey(key), text);
    await tester.pumpAndSettle();
  }

  Future<void> fill(String plate, {int length = 45, int height = 15, int weight = 1500}) async {
    await type('plate-field', plate);
    await type('length-field', '$length');
    await type('height-field', '$height');
    await type('weight-field', '$weight');
  }

  Future<void> checkIn(
    String plate, {
    int length = 45,
    int height = 15,
    int weight = 1500,
    int lane = 2,
  }) async {
    await fill(plate, length: length, height: height, weight: weight);
    await tap('lane-$lane');
    await tap('confirm-boarding');
  }

  String textOf(String key) => tester.widget<Text>(present(key)).data ?? '';

  void textContains(String key, String expected) =>
      check(textOf(key).contains(expected), '"$key" contains "$expected"', textOf(key));

  EditableText editable(String key) => tester.widget<EditableText>(
        find.descendant(of: present(key), matching: find.byType(EditableText)),
      );

  void tapTarget(String key) {
    final size = tester.getSize(present(key));
    check(size.width >= 48 && size.height >= 48, '"$key" is at least 48×48', size);
  }

  /// Scrolls the detail pane until [key] is built and on screen.
  Future<void> scrollDetailTo(String key) async {
    await tester.scrollUntilVisible(
      byKey(key),
      200,
      scrollable:
          find.descendant(of: present('pane-detail'), matching: find.byType(Scrollable)).first,
    );
    await tester.pumpAndSettle();
  }

  /// Exactly one ledger row per plate, one key per vehicle, in this order.
  void ledgerIs(List<String> plates) {
    final actual = [for (final e in harbor.ledger) e['plate']];
    check(actual.join('|') == plates.join('|'), 'ledger plates in order: $plates', actual);
    for (final row in harbor.ledger) {
      final keys = harbor.keysOf(row['sailingId'] as String, row['plate'] as String);
      check(keys.length == 1, 'one idempotency key for ${row['plate']}', keys);
    }
  }
}
