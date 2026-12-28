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

  test('every pointer names a symbol that is in its file', () {
    // The pointer used to carry a line number, and a line number is a date: the
    // first edit above it moves the symbol and the pointer goes stale, which is
    // what happened when 6-8-1 went into the frame path and _jointChecks moved
    // from 822 to 842. A number that moves by itself is not a reference; the
    // name is. `file.dart#symbol` is resolved by looking the symbol up, so it
    // can only fail when the symbol is gone - which is the thing worth failing
    // on.
    final stale = <String>[];
    for (final m in where.allMatches(source)) {
      final pointer = m.group(1)!;
      for (final part in pointer.split(RegExp(r'[·,]'))) {
        final p = part.trim();
        final hit = RegExp(r'([\w/]+\.dart)#(\w+)').firstMatch(p);
        if (hit == null) {
          if (p.contains(':')) stale.add('$pointer -> a line number, not a name');
          continue;
        }
        final file = _resolve(hit.group(1)!);
        if (file == null) {
          stale.add('$pointer -> no such file');
          continue;
        }
        final symbol = hit.group(2)!;
        final text = File(file).readAsStringSync();
        final decl = RegExp(
          r'^[A-Za-z_<].*\b' + RegExp.escape(symbol) + r'\s*\(',
          multiLine: true,
        );
        if (!decl.hasMatch(text) && !text.contains(symbol)) {
          stale.add('$pointer -> $symbol is not in $file');
        }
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
