// Helpers shared by the verifier scripts. Run everything from the repo root.
import 'dart:convert';
import 'dart:io';

/// Exit codes used by every verifier script.
const int passed = 0;
const int behaviourFailure = 1;
const int infrastructureError = 2;

class InfraError implements Exception {
  InfraError(this.message);
  final String message;
}

/// `flutter` next to the running `dart` binary, or FLUTTER_ROOT, or PATH.
String flutterCommand() {
  final name = Platform.isWindows ? 'flutter.bat' : 'flutter';
  var dir = File(Platform.resolvedExecutable).parent;
  // <flutter>/bin/cache/dart-sdk/bin/dart
  for (var i = 0; i < 3; i++) {
    dir = dir.parent;
  }
  for (final candidate in [
    if (Platform.environment['FLUTTER_ROOT'] case final root?) '$root/bin/$name',
    '${dir.path}/$name',
  ]) {
    if (File(candidate).existsSync()) return candidate;
  }
  return name;
}

Future<ProcessResult> flutter(List<String> arguments, Directory cwd) => Process.run(
      flutterCommand(),
      arguments,
      workingDirectory: cwd.path,
      runInShell: Platform.isWindows,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );

const Set<String> _notCopied = {
  'build',
  '.dart_tool',
  'test',
  '.flutter-plugins',
  '.flutter-plugins-dependencies',
  'dart_test.yaml',
};

/// Copies an app without its build output or its own tests.
void copyApp(Directory from, Directory to) {
  to.createSync(recursive: true);
  for (final entity in from.listSync(followLinks: false)) {
    final name = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    if (_notCopied.contains(name)) continue;
    if (entity is Directory) {
      copyApp(entity, Directory('${to.path}/$name'));
    } else if (entity is File) {
      entity.copySync('${to.path}/$name');
    }
  }
}

Directory makeTemp(String prefix) => Directory.systemTemp.createTempSync(prefix);

void removeTemp(Directory dir) {
  try {
    dir.deleteSync(recursive: true);
  } on FileSystemException {
    stderr.writeln('warning: could not remove a temporary directory');
  }
}

/// Replaces machine-specific paths so reports can be shared.
String sanitize(String text, {Directory? temp}) {
  final env = Platform.environment;
  final replacements = <String, String>{
    if (temp != null) temp.path: '<tmp>',
    Directory.current.path: '<repo>',
    Directory.systemTemp.path: '<systmp>',
    if (env['USERPROFILE'] ?? env['HOME'] case final home?) home: '<home>',
  };
  var out = text;
  replacements.forEach((path, label) {
    for (final form in {
      path,
      path.replaceAll(r'\', '/'),
      path.replaceAll(r'\', r'\\'),
    }) {
      out = out.replaceAll(RegExp(RegExp.escape(form), caseSensitive: false), label);
    }
  });
  return out;
}

void writeJson(String path, Object data, {Directory? temp}) {
  final file = File(path)..parent.createSync(recursive: true);
  file.writeAsStringSync('${sanitize(const JsonEncoder.withIndent('  ').convert(data), temp: temp)}\n');
}

String? option(List<String> args, String name) {
  final at = args.indexOf(name);
  if (at < 0) return null;
  if (at + 1 >= args.length) throw InfraError('$name needs a value');
  return args[at + 1];
}
