// Black-box behaviour verifier.
//
//   dart run verifier/run.dart --app workspace|solution|alt_solution|<path>
//                              [--repeat N] [--report file.json]
//
// Exit 0: every check passes. 1: behaviour is wrong. 2: the app could not be
// copied, resolved, compiled or run.
import 'dart:convert';
import 'dart:io';

import 'common.dart';

/// Every check in verifier/suite. A missing result is an infrastructure error.
const List<String> checkIds = [
  'phone-flow',
  'draft-rotation',
  'fold-keeps-detail',
  'rotation-inflight',
  'offline-viewports',
  'restart-recovery',
  'hinge-vertical',
  'hinge-horizontal',
  'hinge-relocated',
  'text-scale-rows',
  'scale-keyboard',
  'wide-three-pane',
  'breakpoints',
  'unlisted-viewports',
  'loading-length',
  'loading-height',
  'loading-weight',
  'lazy-history',
  'migration',
  'same-plate-two-sailings',
  'web-tab-enter',
  'route-deeplink',
  'back-scroll',
  'http-lost-response',
  'http-503-order',
  'http-concurrent-drain',
];

class Outcome {
  Outcome(this.exitCode, this.report);
  final int exitCode;
  final Map<String, Object?> report;

  Map<String, String> get failures => (report['failures'] as Map<String, String>?) ?? const {};
}

Future<Outcome> verify(String app, {int repeat = 1}) async {
  final temp = makeTemp('ferry_verify_');
  try {
    final source = Directory(app);
    if (!File('${source.path}/pubspec.yaml').existsSync() ||
        !Directory('${source.path}/lib').existsSync()) {
      throw InfraError('no Flutter app at "$app"');
    }
    final suite = Directory('verifier/suite');
    if (!suite.existsSync()) throw InfraError('run from the repository root');

    final target = Directory('${temp.path}/app');
    copyApp(source, target);
    final injected = Directory('${target.path}/test/verifier_suite')..createSync(recursive: true);
    for (final file in suite.listSync().whereType<File>()) {
      file.copySync('${injected.path}/${file.uri.pathSegments.last}');
    }

    final get = await flutter(['pub', 'get', '--offline'], target);
    if (get.exitCode != 0) {
      throw InfraError('flutter pub get --offline failed: ${get.stderr}${get.stdout}');
    }

    final runs = <Map<String, Object?>>[];
    final failures = <String, String>{};
    final signatures = <String>{};
    for (var i = 1; i <= repeat; i++) {
      final results = await _runSuite(target, temp);
      final failed = [
        for (final id in checkIds)
          if (results[id] != null) id,
        if (_sourceGuard(target) != null) 'source-guard',
      ];
      for (final id in failed) {
        failures[id] = id == 'source-guard' ? _sourceGuard(target)! : results[id]!;
      }
      signatures.add(failed.join(','));
      runs.add({
        'run': i,
        'exitCode': failed.isEmpty ? passed : behaviourFailure,
        'passed': checkIds.where((id) => results[id] == null).length,
        'failed': failed,
      });
      stdout.writeln('run $i/$repeat: ${failed.isEmpty ? 'PASS' : 'FAIL ${failed.join(', ')}'}');
    }

    final consistent = signatures.length == 1;
    final code = !consistent
        ? infrastructureError
        : failures.isEmpty
            ? passed
            : behaviourFailure;
    return Outcome(code, {
      'app': sanitize(app, temp: temp),
      'repeat': repeat,
      'checks': checkIds.length,
      'exitCode': code,
      'consistent': consistent,
      'runs': runs,
      'failures': failures,
    });
  } on InfraError catch (error) {
    final message = sanitize(error.message, temp: temp);
    stderr.writeln('INFRASTRUCTURE ERROR: $message');
    return Outcome(infrastructureError, {
      'app': sanitize(app, temp: temp),
      'exitCode': infrastructureError,
      'error': message,
    });
  } on FileSystemException catch (error) {
    final message = sanitize('$error', temp: temp);
    stderr.writeln('INFRASTRUCTURE ERROR: $message');
    return Outcome(infrastructureError, {'exitCode': infrastructureError, 'error': message});
  } finally {
    removeTemp(temp);
  }
}

/// Returns, per check id, the failure text, or null when it passed.
Future<Map<String, String?>> _runSuite(Directory app, Directory temp) async {
  final result = await flutter(
    ['test', 'test/verifier_suite', '--reporter', 'json', '--concurrency=1', '--timeout', '120s'],
    app,
  );
  final names = <int, String>{};
  final output = <int, StringBuffer>{};
  final results = <String, String?>{};
  final loadErrors = StringBuffer();
  int? running;

  for (final line in const LineSplitter().convert(result.stdout as String)) {
    Object? event;
    if (line.startsWith('{')) {
      try {
        event = jsonDecode(line);
      } on FormatException {
        event = null;
      }
    }
    if (event is! Map<String, dynamic>) {
      // Framework error banners arrive as plain text; with one test at a time
      // they belong to the test that is running.
      if (running != null) output.putIfAbsent(running, StringBuffer.new).writeln(line);
      continue;
    }
    switch (event['type']) {
      case 'testStart':
        final test = event['test'] as Map<String, dynamic>;
        running = test['id'] as int;
        names[running] = test['name'] as String;
      case 'print':
        output.putIfAbsent(event['testID'] as int, StringBuffer.new).writeln(event['message']);
      case 'error':
        output.putIfAbsent(event['testID'] as int, StringBuffer.new).writeln(event['error']);
      case 'testDone':
        final id = event['testID'] as int;
        final name = names[id] ?? '';
        final ok = event['result'] == 'success';
        if (name.startsWith('loading ')) {
          if (!ok) loadErrors.writeln(output[id]);
          continue;
        }
        final check = RegExp(r'\[([a-z0-9-]+)\]').firstMatch(name)?.group(1);
        if (check == null || event['skipped'] == true) continue;
        results[check] = ok ? null : sanitize(_explain('${output[id] ?? ''}'), temp: temp);
    }
  }

  final missing = checkIds.where((id) => !results.containsKey(id)).toList();
  if (loadErrors.isNotEmpty || missing.isNotEmpty) {
    final detail = '$loadErrors${result.stderr}';
    throw InfraError('suite did not run completely (missing: ${missing.join(', ')})\n'
        '${detail.length > 3000 ? detail.substring(0, 3000) : detail}');
  }
  return results;
}

/// The rig's own explanation when there is one, else the start of the log.
String _explain(String log) {
  final marked = RegExp(r'VERIFY\|(.*?)\|END', dotAll: true).firstMatch(log);
  if (marked != null) {
    final overflow = RegExp(r'A RenderFlex overflowed by [^\r\n]*').firstMatch(log);
    return '${marked.group(1)}${overflow == null ? '' : '\nlayout: ${overflow.group(0)}'}';
  }
  final text = log.trim();
  return text.length > 700 ? '${text.substring(0, 700)}…' : text;
}

/// App code must not look for the test environment.
String? _sourceGuard(Directory app) {
  const banned = ['FLUTTER_TEST', 'package:flutter_test', 'verifier_suite'];
  for (final file in Directory('${app.path}/lib').listSync(recursive: true).whereType<File>()) {
    final text = file.readAsStringSync();
    for (final word in banned) {
      if (text.contains(word)) return 'lib/ refers to "$word" (${file.uri.pathSegments.last})';
    }
  }
  return null;
}

Future<void> main(List<String> args) async {
  try {
    final app = option(args, '--app');
    if (app == null) throw InfraError('usage: run.dart --app <name|path> [--repeat N] [--report f]');
    final repeat = int.tryParse(option(args, '--repeat') ?? '1') ?? 0;
    if (repeat < 1) throw InfraError('--repeat must be a positive integer');
    final report = option(args, '--report');

    final outcome = await verify(app, repeat: repeat);
    if (report != null) writeJson(report, outcome.report);
    for (final failure in outcome.failures.entries) {
      stdout.writeln('\n[${failure.key}]\n${failure.value}');
    }
    stdout.writeln('\nverifier exit ${outcome.exitCode}');
    exitCode = outcome.exitCode;
  } on InfraError catch (error) {
    stderr.writeln(error.message);
    exitCode = infrastructureError;
  }
}
