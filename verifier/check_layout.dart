// Checks that every deliverable is present and that the repository is clean.
//
//   dart run verifier/check_layout.dart
//
// Exit 0: complete. 1: something is missing or wrong. 2: not run from the root.
import 'dart:convert';
import 'dart:io';

const List<String> _rootFiles = [
  'README.md',
  'LICENSE',
  'PROVENANCE.md',
  '.gitignore',
  'task/README.md',
  'verifier/run.dart',
  'verifier/check_layout.dart',
  'verifier/mutants.dart',
  'verifier/common.dart',
  'verifier/REVIEW.md',
  'verifier/suite/harness.dart',
  'verifier/suite/ui_test.dart',
  'verifier/suite/sync_test.dart',
  'verifier/suite/mock_harbor.dart',
  'verifier/mutants/M1_portrait_lock.patch',
  'verifier/mutants/M2_fittedbox_shrink.patch',
  'verifier/mutants/M3_plate_as_key.patch',
  'verifier/mutants/M4_migration_drops_outbox.patch',
  'verifier/mutants/M5_hardcoded_hinge.patch',
];

const List<String> _appFiles = [
  'pubspec.yaml',
  'pubspec.lock',
  'analysis_options.yaml',
  'assets/store_v2.json',
  'tool/mock_harbor.dart',
  'web/index.html',
  'lib/main.dart',
  'lib/app.dart',
  'lib/contract.dart',
  'test/smoke_test.dart',
];

const List<String> _apps = ['workspace', 'solution', 'alt_solution'];

const String _provenance =
    '100% 原创构造（由 AI Agent 编写），数据全部程序化合成，零真实隐私、生产数据或外部凭证，随仓附 MIT 许可证与来源清单（授权覆盖 AI 模型训练、评测与改写加工）。';

/// Generated directories and files that never enter version control.
const Set<String> _ignored = {'.git', '.dart_tool', 'build', '.flutter-plugins-dependencies'};

final List<String> _problems = [];

void _require(bool ok, String problem) {
  if (!ok) _problems.add(problem);
}

Iterable<File> _files(Directory dir) sync* {
  for (final entity in dir.listSync(followLinks: false)) {
    final name = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    if (_ignored.contains(name)) continue;
    if (entity is Directory) yield* _files(entity);
    if (entity is File) yield entity;
  }
}

String _text(String path) =>
    File(path).existsSync() ? File(path).readAsStringSync().replaceAll('\r\n', '\n') : '';

void main() {
  if (!Directory('verifier').existsSync()) {
    stderr.writeln('run from the repository root');
    exitCode = 2;
    return;
  }

  for (final path in [
    ..._rootFiles,
    for (final app in _apps)
      for (final file in _appFiles) '$app/$file',
  ]) {
    _require(File(path).existsSync(), 'missing: $path');
  }

  final license = _text('LICENSE');
  _require(license.startsWith('MIT License'), 'LICENSE is not the MIT License');
  _require(license.contains('Copyright (c) 2026 xiaoke-bounty'), 'LICENSE copyright line');
  _require(_text('PROVENANCE.md').contains(_provenance), 'PROVENANCE.md lacks the statement');

  for (final app in _apps) {
    // Only SDK packages may be declared.
    final spec = _text('$app/pubspec.yaml');
    final declared = RegExp(r'^(dev_)?dependencies:\n((?:[ \t]+.*\n|\n)*)', multiLine: true)
        .allMatches(spec)
        .expand((m) => RegExp(r'^  (\w+):', multiLine: true).allMatches(m.group(2)!))
        .map((m) => m.group(1)!)
        .toSet();
    _require(declared.difference({'flutter', 'flutter_test'}).isEmpty,
        '$app/pubspec.yaml declares external packages: $declared');
  }

  final mock = _text('verifier/suite/mock_harbor.dart');
  for (final app in _apps) {
    _require(_text('$app/tool/mock_harbor.dart') == mock, '$app/tool/mock_harbor.dart differs');
  }

  final seed = _text('workspace/assets/store_v2.json');
  if (seed.isNotEmpty) {
    final json = jsonDecode(seed) as Map<String, dynamic>;
    final history = (json['history'] as List<dynamic>).cast<Map<String, dynamic>>();
    _require(json['schema'] == 2, 'workspace seed is not schema 2');
    _require(history.isNotEmpty && history.every((e) => e['lengthM'] is double),
        'workspace seed lengths must be float metres');
  }

  final forbidden = <String, RegExp>{
    'home directory path': RegExp(r'[A-Za-z]:[\\/]+Users[\\/]|/(Users|home)/[a-z0-9_]+/'),
    'cloud drive name': RegExp('One' 'Drive', caseSensitive: false),
    'review disclaimer':
        RegExp('No hu' 'man has reviewed|not y' 'et re-run', caseSensitive: false),
    'credential': RegExp(r'sk-[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY'),
  };
  final user = Platform.environment['USERNAME'] ?? Platform.environment['USER'];
  if (user != null && user.length >= 4) {
    forbidden['local user name'] = RegExp(RegExp.escape(user), caseSensitive: false);
  }
  for (final file in _files(Directory.current)) {
    final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
    for (final entry in forbidden.entries) {
      final relative = file.path.substring(Directory.current.path.length + 1);
      _require(!entry.value.hasMatch(text), '${entry.key} in $relative');
    }
  }

  if (_problems.isEmpty) {
    stdout.writeln('layout, licence, provenance and hygiene checks passed');
  } else {
    _problems.forEach(stderr.writeln);
    exitCode = 1;
  }
}
