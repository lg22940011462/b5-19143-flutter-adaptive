import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tide_ferry/data/migration.dart';
import 'package:tide_ferry/domain/loading_rules.dart';
import 'package:tide_ferry/domain/models.dart';

Boarding onLane(int lane, {int length = 48, int weight = 1000}) => Boarding(
      id: 'x',
      sailingId: 'S101',
      plate: 'p',
      lengthDm: length,
      heightDm: 15,
      weightKg: weight,
      lane: lane,
      at: '',
    );

String? check(List<Boarding> onBoard,
        {int lane = 1, int length = 40, int height = 15, int weight = 1}) =>
    rejectionReason(onBoard, lane: lane, lengthDm: length, heightDm: height, weightKg: weight);

void main() {
  test('lane length counts one gap between neighbours', () {
    final onBoard = [onLane(1), onLane(1, length: 52)];
    expect(usedDm(onBoard, 1), 105);
    expect(usedAfter(onBoard, 1, 310), 420);
    expect(check(onBoard, length: 310), isNull);
    expect(check(onBoard, length: 311), contains('421'));
  });

  test('height limits differ by lane', () {
    expect(check([], lane: 3, height: 21), isNull);
    expect(check([], lane: 3, height: 22), isNotNull);
    expect(check([], lane: 4, height: 22), isNotNull);
    expect(check([], lane: 2, height: 42), isNull);
    expect(check([], lane: 2, height: 43), isNotNull);
  });

  test('side weight difference may reach but not exceed 8000 kg', () {
    expect(check([], weight: 8000), isNull);
    expect(check([], weight: 8001), contains('8001'));
    expect(check([onLane(1, weight: 8000)], lane: 2, weight: 16000), isNull);
  });

  test('migration converts metres once and keeps every entry', () {
    final v2 = jsonDecode('{"schema":2,"sailings":[],'
        '"history":[{"id":"H1","sailingId":"S101","plate":"p","lengthM":4.8}],'
        '"outbox":[{"id":"Q1","sailingId":"S101","plate":"琼Z","lengthM":5.2}]}')
        as Map<String, dynamic>;
    final v3 = migrateStore(v2);
    final history = (v3['history'] as List<dynamic>).single as Map<String, dynamic>;
    final queued = (v3['outbox'] as List<dynamic>).single as Map<String, dynamic>;
    expect(history['lengthDm'], 48);
    expect(queued['lengthDm'], 52);
    expect(queued['key'], matches(r'^v2-Q1-S101-[A-Za-z0-9_\-=]+$'));
    expect(migrateStore(v3), v3);
    expect(migrateStore(v2), v3);
  });
}
