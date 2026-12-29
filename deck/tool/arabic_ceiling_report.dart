// Prints every engine Arabic ceiling beside the count the guard actually makes,
// so the two can be compared without a second counting rule.
//
// The first pass at this audit counted every line holding an Arabic letter and
// reported seven ceilings as wrong. The guard skips comments and allows a
// clause item's letter, and counted its way only four were wrong. A count taken
// with a different rule than the guard's is not a second opinion, it is a
// different number about a different thing.
//
// Run: dart run tool/arabic_ceiling_report.dart
//      dart run tool/arabic_ceiling_report.dart --fail-on-wide  (exit 1 when any
//      ceiling allows more Arabic than its file holds)
import 'dart:io';

import '../test/l10n/arabic_scan.dart';

void main(List<String> args) {
  final String guard =
      File('test/l10n/engine_language_guard_test.dart').readAsStringSync();
  final RegExp entry = RegExp(r"^\s*'(lib/engine/[^']+)':\s*(\d+),", multiLine: true);
  final Map<String, int> ceilings = <String, int>{
    for (final RegExpMatch m in entry.allMatches(guard)) m.group(1)!: int.parse(m.group(2)!),
  };

  final List<List<String>> wide = <List<String>>[];
  final List<List<String>> over = <List<String>>[];
  final List<List<String>> exact = <List<String>>[];
  ceilings.forEach((String path, int ceiling) {
    final File f = File(path);
    if (!f.existsSync()) {
      over.add(<String>[path, '$ceiling', 'missing', '-']);
      return;
    }
    final int real = arabicViolations(path, f.readAsLinesSync()).length;
    final List<String> row = <String>[path, '$ceiling', '$real', '${ceiling - real}'];
    if (ceiling > real) {
      wide.add(row);
    } else if (ceiling < real) {
      over.add(row);
    } else {
      exact.add(row);
    }
  });

  void table(String title, List<List<String>> rows) {
    stdout.writeln('\n$title (${rows.length})');
    stdout.writeln('ceiling  real  diff  file');
    for (final List<String> r in rows) {
      stdout.writeln('${r[1].padLeft(7)}  ${r[2].padLeft(4)}  ${r[3].padLeft(4)}  ${r[0]}');
    }
  }

  table('wide: the ceiling allows more than the file holds', wide);
  table('over: the file holds more than the ceiling allows', over);
  stdout.writeln('\nexact: ${exact.length} of ${ceilings.length}');

  if (args.contains('--fail-on-wide') && wide.isNotEmpty) {
    stderr.writeln('${wide.length} ceiling(s) allow more Arabic than their '
        'file holds: tighten each to the count above, in a commit that says '
        'where the number came from.');
    exit(1);
  }
}
