/// Deterministic harbor server for local runs and sync tests.
///
///   dart run tool/mock_harbor.dart [--port N]     (default port 0)
///
/// GET  /sailings   fixed sailing list
/// POST /boardings  header `Idempotency-Key`; 201 new, 200 replay, 400 invalid
/// POST /_fault     {"timeout": [1, 2], "503": [3]}: faults keyed by the order
///                  of the boarding requests that follow, starting at 1.
///                  "timeout" records the boarding and drops the connection
///                  without answering; "503" records nothing.
/// GET  /_ledger    every accepted boarding, in arrival order
library;

import 'dart:convert';
import 'dart:io';

const List<Map<String, String>> _sailings = [
  {'id': 'S101', 'title': '潮汐渡口 → 望潮屿 07:30', 'departure': '2026-08-01T07:30'},
  {'id': 'S102', 'title': '潮汐渡口 → 望潮屿 11:30', 'departure': '2026-08-01T11:30'},
  {'id': 'S103', 'title': '望潮屿 → 潮汐渡口 16:00', 'departure': '2026-08-01T16:00'},
  {'id': 'S104', 'title': '潮汐渡口 → 白鹭洲 08:10', 'departure': '2026-08-02T08:10'},
  {'id': 'S105', 'title': '白鹭洲 → 潮汐渡口 17:40', 'departure': '2026-08-02T17:40'},
];

class MockHarbor {
  MockHarbor._(this._server) {
    _server.listen(_handle);
  }

  static Future<MockHarbor> start({int port = 0}) async =>
      MockHarbor._(await HttpServer.bind(InternetAddress.loopbackIPv4, port));

  final HttpServer _server;
  final List<Map<String, Object?>> ledger = [];
  Set<int> _timeouts = {};
  Set<int> _unavailable = {};
  int _sequence = 0;

  String get baseUrl => 'http://127.0.0.1:${_server.port}';

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Headers', 'Content-Type, Idempotency-Key')
      ..set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    try {
      final path = request.uri.path;
      if (request.method == 'OPTIONS') {
        await _reply(response, 204, null);
      } else if (request.method == 'GET' && path == '/sailings') {
        await _reply(response, 200, _sailings);
      } else if (request.method == 'GET' && path == '/_ledger') {
        await _reply(response, 200, ledger);
      } else if (request.method == 'POST' && path == '/_fault') {
        final json = jsonDecode(await utf8.decodeStream(request)) as Map<String, dynamic>;
        _timeouts = {...(json['timeout'] as List<dynamic>? ?? []).cast<int>()};
        _unavailable = {...(json['503'] as List<dynamic>? ?? []).cast<int>()};
        _sequence = 0;
        await _reply(response, 200, {'ok': true});
      } else if (request.method == 'POST' && path == '/boardings') {
        await _board(request);
      } else {
        await _reply(response, 404, {'error': 'not found'});
      }
    } on FormatException catch (error) {
      await _reply(response, 400, {'error': error.message});
    }
  }

  Future<void> _board(HttpRequest request) async {
    final response = request.response;
    final sequence = ++_sequence;
    final text = await utf8.decodeStream(request);
    if (_unavailable.contains(sequence)) {
      await _reply(response, 503, {'error': 'unavailable'});
      return;
    }
    final key = request.headers.value('Idempotency-Key');
    final body = jsonDecode(text);
    if (key == null || key.isEmpty || body is! Map<String, dynamic> || !_valid(body)) {
      await _reply(response, 400, {'error': 'invalid boarding'});
      return;
    }
    final replay = ledger.any((e) => e['key'] == key);
    if (!replay) ledger.add({...body, 'key': key});
    if (_timeouts.contains(sequence)) {
      final socket = await response.detachSocket(writeHeaders: false);
      socket.destroy();
      return;
    }
    await _reply(response, replay ? 200 : 201, {'key': key, 'replay': replay});
  }

  static bool _valid(Map<String, dynamic> body) =>
      body['sailingId'] is String &&
      body['plate'] is String &&
      ['lengthDm', 'heightDm', 'weightKg', 'lane'].every((f) => body[f] is int);

  static Future<void> _reply(HttpResponse response, int status, Object? body) async {
    response.statusCode = status;
    if (body != null) {
      response.headers.contentType = ContentType.json;
      response.add(utf8.encode(jsonEncode(body)));
    }
    await response.close();
  }
}

Future<void> main(List<String> args) async {
  final at = args.indexOf('--port');
  final harbor = await MockHarbor.start(port: at >= 0 ? int.parse(args[at + 1]) : 0);
  stdout.writeln('mock harbor listening on ${harbor.baseUrl}');
}
