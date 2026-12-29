// Negative controls: each patch is applied to a temporary copy of solution/.
// The copy must compile and must fail its target check. alt_solution/ must
// pass.
//
//   dart run verifier/mutants.dart [--report file.json]
//
// Exit 0: all mutants caught and alt_solution passes. 1: otherwise.
// 2: a patch did not apply, or a tool could not run.
import 'dart:convert';
import 'dart:io';

import 'common.dart';
import 'run.dart' as runner;

const List<({String id, String patch, String target, String idea})> mutants = [
  (
    id: 'M1',
    patch: 'M1_portrait_lock.patch',
    target: 'wide-three-pane',
    idea: 'lock portrait and always show one pane',
  ),
  (
    id: 'M2',
    patch: 'M2_fittedbox_shrink.patch',
    target: 'text-scale-rows',
    idea: 'keep a fixed row height and shrink the text with FittedBox',
  ),
  (
    id: 'M3',
    patch: 'M3_plate_as_key.patch',
    target: 'same-plate-two-sailings',
    idea: 'derive the idempotency key from the plate',
  ),
  (
    id: 'M4',
    patch: 'M4_migration_drops_outbox.patch',
    target: 'migration',
    idea: 'migration discards the pending queue',
  ),
  (
    id: 'M5',
    patch: 'M5_hardcoded_hinge.patch',
    target: 'hinge-relocated',
    idea: 'assume the hinge is centred at x = 442',
  ),
];

/// Applies a unified diff. Each hunk's old text must occur exactly once.
void applyPatch(Directory app, String patch) {
  String? path;
  var inHunk = false;
  final before = <String>[];
  final after = <String>[];
  var applied = 0;

  void flush() {
    if (before.isEmpty && after.isEmpty) return;
    final file = File('${app.path}/$path');
    final text = file.readAsStringSync().replaceAll('\r\n', '\n');
    final old = '${before.join('\n')}\n';
    final count = old.allMatches(text).length;
    if (count != 1) throw InfraError('hunk for $path matches $count times');
    file.writeAsStringSync(text.replaceFirst(old, '${after.join('\n')}\n'));
    before.clear();
    after.clear();
    applied++;
  }

  for (final line in const LineSplitter().convert(patch)) {
    if (line.startsWith('diff --git')) {
      flush();
      inHunk = false;
    } else if (line.startsWith('@@')) {
      flush();
      inHunk = true;
    } else if (!inHunk) {
      if (line.startsWith('+++ b/')) path = line.substring(6).trim();
    } else if (line.startsWith('-')) {
      before.add(line.substring(1));
    } else if (line.startsWith('+')) {
      after.add(line.substring(1));
    } else if (line.startsWith(' ') || line.isEmpty) {
      final context = line.isEmpty ? '' : line.substring(1);
      before.add(context);
      after.add(context);
    }
  }
  flush();
  if (applied == 0) throw InfraError('patch has no hunks');
}

Future<Map<String, Object?>> _tryMutant(
    ({String id, String patch, String target, String idea}) mutant) async {
  final temp = makeTemp('ferry_${mutant.id}_');
  try {
    copyApp(Directory('solution'), temp);
    applyPatch(temp, File('verifier/mutants/${mutant.patch}').readAsStringSync());

    final get = await flutter(['pub', 'get', '--offline'], temp);
    if (get.exitCode != 0) throw InfraError('pub get failed for ${mutant.id}');
    final analyze =
        await flutter(['analyze', '--no-fatal-infos', '--no-fatal-warnings'], temp);
    final compiles = analyze.exitCode == 0;

    final outcome = await runner.verify(temp.path);
    if (outcome.exitCode == infrastructureError) {
      throw InfraError('verifier could not run ${mutant.id}: ${outcome.report['error']}');
    }
    final targetFailed = outcome.failures.containsKey(mutant.target);
    return {
      'id': mutant.id,
      'idea': mutant.idea,
      'patch': 'verifier/mutants/${mutant.patch}',
      'compiles': compiles,
      'verifierExit': outcome.exitCode,
      'target': mutant.target,
      'targetFailed': targetFailed,
      'caught': compiles && outcome.exitCode == behaviourFailure && targetFailed,
      'allFailures': outcome.failures.keys.toList(),
      'targetMessage': outcome.failures[mutant.target],
    };
  } finally {
    removeTemp(temp);
  }
}

Future<void> main(List<String> args) async {
  try {
    final report = option(args, '--report');
    final results = <Map<String, Object?>>[];
    for (final mutant in mutants) {
      stdout.writeln('--- ${mutant.id}: ${mutant.idea}');
      final result = await _tryMutant(mutant);
      results.add(result);
      stdout.writeln('${mutant.id} ${result['caught'] == true ? 'caught' : 'SURVIVED'}: '
          'compiles=${result['compiles']} exit=${result['verifierExit']} '
          '${mutant.target} failed=${result['targetFailed']}');
    }

    stdout.writeln('--- alt_solution');
    final alt = await runner.verify('alt_solution');
    final caught = results.where((r) => r['caught'] == true).length;
    final code = alt.exitCode == infrastructureError
        ? infrastructureError
        : caught == mutants.length && alt.exitCode == passed
            ? passed
            : behaviourFailure;
    stdout.writeln('mutants caught: $caught/${mutants.length}; '
        'alt_solution exit ${alt.exitCode}; exit $code');
    if (report != null) {
      writeJson(report, {'exitCode': code, 'mutants': results, 'altSolution': alt.report});
    }
    exitCode = code;
  } on InfraError catch (error) {
    stderr.writeln('INFRASTRUCTURE ERROR: ${sanitize(error.message)}');
    exitCode = infrastructureError;
  }
}
