import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The detailing catalogue lists what 6-8-2-2 asks and where each item is
/// implemented. That `where` is a pointer the engineer is meant to follow, so
/// it has to land on the code: a stale line number sends him to a place that
/// does not implement the clause, and nothing else in the suite would notice.
void main() {
  final source =
      File('lib/engine/design/seismic/seismic_detailing.dart').readAsStringSync();
  final where = RegExp(r"where:\s*'([^']+)'");

  test('every pointer names a symbol that exists', () {
    final missing = <String>[];
    for (final m in where.allMatches(source)) {
      final pointer = m.group(1)!;
      // A pointer may name two files separated by a middot or a comma; every
      // one of them has to exist.
      for (final part in pointer.split(RegExp(r'[·,]'))) {
        final p = part.trim();
        if (p.isEmpty) continue;
        final file = p.split(':').first.trim();
        if (file.endsWith('.dart') && _resolve(file) == null) {
          missing.add('$pointer -> $file');
        }
      }
    }
    expect(missing, isEmpty, reason: 'pointers to files that are not there:\n$missing');
  });

  test('a pointer with a line number lands on the symbol it names', () {
    final stale = <String>[];
    for (final m in where.allMatches(source)) {
      final pointer = m.group(1)!;
      final hit = RegExp(r'([\w/]+\.dart):(\d+)\s+(\w+)').firstMatch(pointer);
      if (hit == null) continue;
      final file = _resolve(hit.group(1)!)!;
      final line = int.parse(hit.group(2)!);
      final symbol = hit.group(3)!;
      final lines = File(file).readAsLinesSync();
      // A declaration sits at the left margin; a call site is indented. Take
      // the declaration, so a pointer lands on the definition it names.
      final decl = RegExp('^[A-Za-z_<].*\\b' + symbol + r'\s*\(');
      var at = lines.indexWhere((l) => decl.hasMatch(l));
      if (at < 0) at = lines.indexWhere((l) => l.contains(symbol));
      if (at < 0) {
        stale.add('$pointer -> $symbol is not in $file');
        continue;
      }
      final declared = at + 1;
      if ((declared - line).abs() > 5) {
        stale.add('$pointer -> $symbol is at line $declared');
      }
    }
    expect(stale, isEmpty, reason: 'stale pointers:\n${stale.join('\n')}');
  });
}

/// Find a file by name anywhere under lib/, so a pointer is checked against
/// the tree rather than against a guessed set of folders.
String? _resolve(String name) {
  final direct = File('lib/$name');
  if (direct.existsSync()) return direct.path;
  for (final e in Directory('lib').listSync(recursive: true)) {
    if (e is File && e.path.endsWith('/$name')) return e.path;
  }
  return null;
}
