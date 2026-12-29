import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const phone = Size(360, 740);
const unfolded = Size(884, 1104);
const tablet = Size(1280, 800);
const web = Size(1440, 900);
const verticalHinge = Rect.fromLTRB(430, 0, 454, 1104);

/// Which of the three panes should be on screen.
void expectPanes(Rig rig, int count) {
  final list = byKey('pane-list').evaluate().length;
  final detail = byKey('pane-detail').evaluate().length;
  final lanes = byKey('pane-lanes').evaluate().length;
  final actual = 'pane-list=$list pane-detail=$detail pane-lanes=$lanes';
  final expected = switch (count) {
    1 => list + detail == 1 && lanes == 0,
    2 => list == 1 && detail == 1 && lanes == 0,
    _ => list == 1 && detail == 1 && lanes == 1,
  };
  rig.check(expected, '$count pane(s)', actual);
}

Future<void> hingeScenario(WidgetTester tester, List<(Size, Rect)> windows) async {
  for (final (size, hinge) in windows) {
    await tester.pumpWidget(const SizedBox.shrink());
    final rig = Rig(tester);
    await rig.viewport(size, hinge: hinge);
    await rig.launch();
    await rig.open('S101');
    for (final key in ['pane-list', 'pane-detail']) {
      final rect = tester.getRect(rig.present(key));
      rig.check(!rect.overlaps(hinge), '$key stays off the hinge $hinge', rect);
    }
    await rig.show('confirm-boarding');
    final button = tester.getRect(byKey('confirm-boarding'));
    final window = Offset.zero & size;
    rig.check(!button.overlaps(hinge), 'confirm-boarding does not cross the hinge', button);
    rig.check(window.contains(button.topLeft) && window.contains(button.bottomRight - const Offset(1, 1)),
        'confirm-boarding fully inside the window', button);
    rig.tapTarget('confirm-boarding');
    await rig.checkIn('琼Z·H0001');
    rig.ledgerIs(['琼Z·H0001']);
    rig.noLayoutErrors();
  }
}

void main() {
  testWidgets('[phone-flow] portrait check-in', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S101');
    rig.textContains('lane-used-1', '105/420');
    await rig.checkIn('琼Z·P0001');
    rig.ledgerIs(['琼Z·P0001']);
    rig.textContains('pending-count', '0');
    rig.textContains('record-count', '3');
    rig.noLayoutErrors();
  });

  testWidgets('[draft-rotation] draft survives rotate and back', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S101');
    await rig.fill('琼Z·R7777', length: 61, height: 19, weight: 2100);
    await rig.tap('lane-2');
    const typed = {
      'plate-field': '琼Z·R7777',
      'length-field': '61',
      'height-field': '19',
      'weight-field': '2100',
    };
    for (final size in [tablet, phone, const Size(740, 360), phone]) {
      await rig.viewport(size);
      for (final e in typed.entries) {
        final actual = rig.editable(e.key).controller.text;
        rig.check(actual == e.value, '${e.key} still "${e.value}"', '"$actual"');
      }
      rig.textContains('selected-lane', '2');
      rig.textContains('detail-title', 'S101');
    }
    rig.ledgerIs([]);
    rig.noLayoutErrors();
  });

  testWidgets('[fold-keeps-detail] unfold and fold keep the sailing', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S102');
    await rig.type('plate-field', '琼Z·F0002');
    await rig.viewport(unfolded, hinge: verticalHinge);
    rig.textContains('detail-title', 'S102');
    expectPanes(rig, 2);
    await rig.viewport(phone);
    expectPanes(rig, 1);
    rig.textContains('detail-title', 'S102');
    final plate = rig.editable('plate-field').controller.text;
    rig.check(plate == '琼Z·F0002', 'plate draft kept after folding', '"$plate"');
    rig.noLayoutErrors();
  });

  testWidgets('[rotation-inflight] rotating during an upload', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S101');
    final gate = rig.harbor.gate = Completer<void>();
    await rig.checkIn('琼Z·I0001');
    await rig.viewport(tablet);
    await rig.open('S101');
    await rig.viewport(phone);
    await rig.viewport(unfolded, hinge: verticalHinge);
    await rig.open('S101');
    rig.steps.add('server answers');
    rig.harbor.gate = null;
    gate.complete();
    await tester.pumpAndSettle();
    rig.ledgerIs(['琼Z·I0001']);
  });

  testWidgets('[offline-viewports] offline queue across layouts', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S101');
    rig.harbor.offline = true;
    rig.steps.add('go offline');
    await rig.checkIn('琼Z·O0001');
    await rig.viewport(tablet);
    await rig.open('S101');
    await rig.checkIn('琼Z·O0002');
    rig.textContains('pending-count', '2');
    await rig.viewport(unfolded, hinge: verticalHinge);
    await rig.open('S101');
    rig.harbor
      ..offline = false
      ..loseResponses = 2;
    rig.steps.add('network back, two responses lost');
    await rig.tap('sync-now');
    await rig.viewport(phone);
    await rig.open('S101');
    for (var i = 0; i < 3; i++) {
      await rig.tap('sync-now');
    }
    rig.ledgerIs(['琼Z·O0001', '琼Z·O0002']);
    rig.textContains('pending-count', '0');
  });

  testWidgets('[restart-recovery] queue survives a restart', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S101');
    rig.harbor.offline = true;
    await rig.checkIn('琼Z·K0001');
    await rig.checkIn('琼Z·K0002');
    rig.harbor
      ..offline = false
      ..loseResponses = 1;
    rig.steps.add('network back, one response lost');
    await rig.tap('sync-now');
    await rig.restart();
    await rig.open('S101');
    await rig.tap('sync-now');
    await rig.tap('sync-now');
    rig.ledgerIs(['琼Z·K0001', '琼Z·K0002']);
    rig.textContains('pending-count', '0');
  });

  testWidgets('[hinge-vertical] 884×1104 with a 24px hinge', (tester) async {
    await hingeScenario(tester, [(unfolded, verticalHinge)]);
  });

  testWidgets('[hinge-horizontal] 24px horizontal hinge', (tester) async {
    await hingeScenario(tester, [
      (const Size(1104, 884), const Rect.fromLTRB(0, 430, 1104, 454)),
    ]);
  });

  testWidgets('[hinge-relocated] hinge at other positions', (tester) async {
    await hingeScenario(tester, [
      (const Size(1000, 800), const Rect.fromLTRB(300, 0, 324, 800)),
      (unfolded, const Rect.fromLTRB(560, 0, 584, 1104)),
      (const Size(800, 1000), const Rect.fromLTRB(0, 610, 800, 634)),
    ]);
  });

  testWidgets('[text-scale-rows] rows grow with 2.0 text', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S101');
    Finder plateText() =>
        find.descendant(of: byKey('record-H0001'), matching: find.textContaining('琼Z·A1001'));
    await rig.scrollDetailTo('record-H0001');
    final before = tester.getRect(plateText()).height;
    await rig.viewport(phone, scale: 2);
    rig.noLayoutErrors();
    await rig.scrollDetailTo('record-H0001');
    rig.noLayoutErrors();
    final after = tester.getRect(plateText()).height;
    rig.check(after >= before * 1.8, 'plate text at least 1.8× taller than at 1.0 ($before)', after);
    final row = tester.getRect(byKey('record-H0001')).inflate(0.5);
    final texts = find.descendant(of: byKey('record-H0001'), matching: find.byType(Text));
    for (var i = 0; i < texts.evaluate().length; i++) {
      final text = tester.getRect(texts.at(i));
      rig.check(row.contains(text.topLeft) && row.contains(text.bottomRight),
          'row text inside its row $row', text);
    }
  });

  testWidgets('[scale-keyboard] 2.0 text with a 300px keyboard', (tester) async {
    for (final (size, hinge) in [
      (phone, null),
      (tablet, null),
      (unfolded, verticalHinge),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      final rig = Rig(tester);
      await rig.viewport(size, hinge: hinge, scale: 2);
      await rig.launch();
      await rig.open('S101');
      await rig.viewport(size, hinge: hinge, scale: 2, keyboard: 300);
      await rig.fill('琼Z·S0001');
      await rig.tap('lane-2');
      await rig.show('confirm-boarding');
      final button = tester.getRect(byKey('confirm-boarding'));
      rig.check(button.top >= 0 && button.bottom <= size.height - 300,
          'confirm-boarding above the keyboard (y ≤ ${size.height - 300})', button);
      rig.tapTarget('confirm-boarding');
      await rig.tap('confirm-boarding');
      rig.ledgerIs(['琼Z·S0001']);
      rig.noLayoutErrors();
    }
  });

  testWidgets('[wide-three-pane] 1280×800 and 1440×900', (tester) async {
    for (final size in [tablet, web]) {
      await tester.pumpWidget(const SizedBox.shrink());
      final rig = Rig(tester);
      await rig.viewport(size);
      await rig.launch();
      await rig.open('S101');
      expectPanes(rig, 3);
      final list = tester.getRect(byKey('pane-list'));
      final detail = tester.getRect(byKey('pane-detail'));
      final lanes = tester.getRect(byKey('pane-lanes'));
      rig.check(list.right <= detail.left && detail.right <= lanes.left,
          'list, entry and lane map side by side', '$list $detail $lanes');
      rig.textContains('lane-used-1', '105/420');
      await rig.type('length-field', '311');
      await rig.tap('lane-1');
      rig.textContains('lane-preview-1', '421');
      for (final key in [
        'confirm-boarding',
        'sync-now',
        'sailing-S101',
        for (var lane = 1; lane <= 4; lane++) 'lane-$lane',
      ]) {
        rig.tapTarget(key);
      }
      rig.noLayoutErrors();
    }
  });

  testWidgets('[breakpoints] 599/600 and 839/840', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S101');
    for (final (width, panes) in [(599, 1), (600, 2), (839, 2), (840, 3), (600, 2), (599, 1)]) {
      await rig.viewport(Size(width.toDouble(), 800));
      expectPanes(rig, panes);
      rig.present('confirm-boarding');
      rig.textContains('detail-title', 'S101');
      rig.noLayoutErrors();
    }
  });

  testWidgets('[unlisted-viewports] sizes the task never mentions', (tester) async {
    for (final (size, panes) in const [
      (Size(412, 915), 1),
      (Size(720, 1000), 2),
      (Size(1024, 600), 3),
      (Size(1600, 700), 3),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      final rig = Rig(tester);
      await rig.viewport(size);
      await rig.launch();
      await rig.open('S101');
      expectPanes(rig, panes);
      rig.tapTarget('confirm-boarding');
      await rig.checkIn('琼Z·U0001');
      rig.ledgerIs(['琼Z·U0001']);
      rig.noLayoutErrors();
    }
  });

  testWidgets('[loading-length] 420 fits, 421 does not', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S101');
    rig.textContains('lane-used-1', '105/420');
    await rig.checkIn('琼Z·L0001', length: 311, lane: 1);
    rig.ledgerIs([]);
    rig.textContains('boarding-message', '421');
    rig.textContains('boarding-message', '420');
    await rig.checkIn('琼Z·L0002', length: 310, lane: 1);
    rig.ledgerIs(['琼Z·L0002']);
    rig.textContains('lane-used-1', '420/420');
    for (final (size, hinge) in [(tablet, null), (unfolded, verticalHinge)]) {
      await rig.viewport(size, hinge: hinge);
      await rig.open('S101');
      rig.textContains('lane-used-1', '420/420');
      await rig.checkIn('琼Z·L0003', length: 1, lane: 1);
      rig.textContains('boarding-message', '426');
      rig.ledgerIs(['琼Z·L0002']);
    }
  });

  testWidgets('[loading-height] 21 and 42 decimetre limits', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S103');
    for (final lane in [3, 4]) {
      await rig.checkIn('琼Z·T0022', height: 22, lane: lane);
      rig.ledgerIs([]);
      rig.textContains('boarding-message', '22');
      rig.textContains('boarding-message', '21');
    }
    await rig.checkIn('琼Z·T0021', height: 21, lane: 3);
    await rig.checkIn('琼Z·T0122', height: 22, lane: 2);
    await rig.checkIn('琼Z·T0043', height: 43, lane: 1);
    rig.textContains('boarding-message', '43');
    await rig.checkIn('琼Z·T0042', height: 42, lane: 1);
    rig.ledgerIs(['琼Z·T0021', '琼Z·T0122', '琼Z·T0042']);
  });

  testWidgets('[loading-weight] 8000 passes, 8001 is blocked', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(phone);
    await rig.launch();
    await rig.open('S103');
    await rig.checkIn('琼Z·W8001', weight: 8001, lane: 1);
    rig.ledgerIs([]);
    rig.textContains('boarding-message', '8001');
    await rig.checkIn('琼Z·W8000', weight: 8000, lane: 1);
    await rig.checkIn('琼Z·W0001', weight: 1, lane: 3);
    rig.textContains('boarding-message', '8001');
    await rig.checkIn('琼Z·W1600', weight: 16000, lane: 2);
    await rig.checkIn('琼Z·W0002', weight: 1, lane: 4);
    rig.textContains('boarding-message', '8001');
    rig.ledgerIs(['琼Z·W8000', '琼Z·W1600']);
  });

  testWidgets('[lazy-history] 2000 rows, few built', (tester) async {
    final history = [
      for (var i = 0; i < 2000; i++) record('H${10000 + i}', 'S101', 'P${10000 + i}', weightKg: 100),
    ];
    for (final size in [phone, tablet]) {
      await tester.pumpWidget(const SizedBox.shrink());
      final rig = Rig(tester, document: seed(history: history));
      await rig.viewport(size);
      await rig.launch();
      await rig.open('S101');
      rig.textContains('record-count', '2000');
      void boundedRows() {
        final built = keysStartingWith('record-H').evaluate().length;
        rig.check(built <= 80, 'at most 80 of 2000 rows built at once', built);
      }

      boundedRows();
      await rig.scrollDetailTo('record-H10030');
      rig.check(keysStartingWith('record-H').evaluate().isNotEmpty, 'history rows shown', 0);
      boundedRows();
      rig.noLayoutErrors();
    }
  });

  testWidgets('[migration] v2 to v3, idempotent, queue kept', (tester) async {
    final v2 = seed(
      history: [...baseHistory, record('H0009', 'S101', '琼Z·C3003', lengthM: 12.3, lane: 2)],
      outbox: [
        record('Q0001', 'S101', '琼Z·M0001', lengthM: 5.9, lane: 2),
        record('Q0002', 'S102', '琼Z·M0002', lengthM: 6.0, lane: 4),
      ],
    );
    final rig = Rig(tester, document: v2);
    rig.harbor.offline = true;
    rig.steps.add('stored v2 data, offline');
    await rig.viewport(phone);
    await rig.launch();

    List<Map<String, dynamic>> entries(Map<String, dynamic> doc, String field) =>
        (doc[field] as List<dynamic>).cast<Map<String, dynamic>>();

    final first = rig.store.document;
    rig.check(first['schema'] == 3, 'stored document upgraded to schema 3', first['schema']);
    final history = entries(first, 'history');
    final queued = entries(first, 'outbox');
    final lengths = [for (final e in history) e['lengthDm']];
    rig.check(lengths.join(',') == '48,52,43,123', 'history lengthDm 48,52,43,123', lengths);
    final queuedLengths = [for (final e in queued) e['lengthDm']];
    rig.check(queuedLengths.join(',') == '59,60', 'both pending entries kept (59,60)', queuedLengths);
    final keys = [for (final e in queued) e['key']];
    rig.check(keys.every((k) => k is String && k.isNotEmpty) && keys.toSet().length == 2,
        'each pending entry has its own key', keys);
    rig.check([...history, ...queued].every((e) => e['lengthDm'] is int && !e.containsKey('lengthM')),
        'only integer lengthDm remains', first);

    await rig.restart();
    rig.check(jsonEncode(rig.store.document) == jsonEncode(first),
        'a second start leaves the v3 document unchanged', rig.store.document);

    rig.harbor.offline = false;
    rig.steps.add('network back');
    await rig.restart();
    await rig.open('S101');
    await rig.tap('sync-now');
    rig.ledgerIs(['琼Z·M0001', '琼Z·M0002']);
    final sentKeys = [for (final e in rig.harbor.ledger) e['key']];
    rig.check(sentKeys.join('|') == keys.join('|'), 'uploads reuse the stored keys', sentKeys);
    final last = rig.store.document;
    rig.check(entries(last, 'history').length == 6 && entries(last, 'outbox').isEmpty,
        '6 history entries and an empty queue', last);
  });

  testWidgets('[same-plate-two-sailings] both boardings count', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(tablet);
    await rig.launch();
    await rig.open('S101');
    await rig.checkIn('琼Z·Y0001');
    await rig.open('S102');
    await rig.checkIn('琼Z·Y0001');
    final sailings = [for (final e in rig.harbor.ledger) e['sailingId']];
    rig.check(sailings.join(',') == 'S101,S102', 'one ledger row for S101 and one for S102', sailings);
  });

  testWidgets('[web-tab-enter] Tab order and Enter submit', (tester) async {
    final rig = Rig(tester);
    await rig.viewport(web);
    await rig.launch();
    await rig.open('S101');
    await rig.tap('plate-field');
    const input = {
      'plate-field': '琼Z·E0001',
      'length-field': '47',
      'height-field': '16',
      'weight-field': '1700',
    };
    var first = true;
    for (final e in input.entries) {
      if (!first) {
        rig.steps.add('Tab');
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      first = false;
      rig.check(rig.editable(e.key).focusNode.hasFocus, '${e.key} has focus', 'focus elsewhere');
      await tester.enterText(byKey(e.key), e.value);
    }
    rig.steps.add('Enter');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    rig.ledgerIs(['琼Z·E0001']);
    rig.check(rig.harbor.ledger.single['lengthDm'] == 47, 'lengthDm 47', rig.harbor.ledger.single);
  });

  testWidgets('[route-deeplink] /sailing/:id opens that sailing', (tester) async {
    for (final size in [phone, tablet]) {
      await tester.pumpWidget(const SizedBox.shrink());
      final rig = Rig(tester);
      tester.platformDispatcher.defaultRouteNameTestValue = '/sailing/S102';
      rig.steps.add('open URL /sailing/S102');
      await rig.viewport(size);
      await rig.launch();
      rig.textContains('detail-title', 'S102');
      rig.noLayoutErrors();
    }
  });

  testWidgets('[back-scroll] system back restores the list position', (tester) async {
    final rig = Rig(tester, document: seed(extraSailings: 30));
    await rig.viewport(phone);
    await rig.launch();
    await tester.scrollUntilVisible(
      byKey('sailing-S215'),
      200,
      scrollable:
          find.descendant(of: rig.present('pane-list'), matching: find.byType(Scrollable)).first,
    );
    await tester.pumpAndSettle();
    await rig.show('sailing-S215');
    final before = tester.getTopLeft(byKey('sailing-S215'));
    await rig.tap('sailing-S215');
    rig.textContains('detail-title', 'S215');
    rig.steps.add('system back');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final after = tester.getTopLeft(rig.present('sailing-S215'));
    rig.check((after - before).distance <= 1, 'list scrolled where it was ($before)', after);
  });
}
