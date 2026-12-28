// A comment in lib/ that names a test file is a claim that the test exists.
//
// Three of those claims were false when this guard was written: the portal
// frame's header pointed at a test file nobody had written, the pile cap's at a
// parity test that was never created, and the layout engine's at a reader that
// does not exist. None of them failed anything, because nothing was reading the
// comments. This does.
//
// The rule: any `test/....dart` path written in a file under lib/ must exist. A
// header may name a test that is absent only by saying so, and that sentence
// goes in _namedAsMissing below, where it is a decision on the record and not a
// silent exception.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Paths a lib file names on purpose because they do NOT exist. Each one is a
/// header saying "there is no such test", which is the honest form of the claim
/// this guard is about. Nothing else belongs here.
const Map<String, String> _namedAsMissing = {
  'test/pile_cap_parity_test.dart':
      'pile_cap_engine: the port has no parity test against his sheet, and the '
          'header says so rather than claiming one.',
  'test/layout_reasons_arabic_render_test.dart':
      'layout_engine: the reader that would walk the LayoutReason calls was '
          'never written, and the header says so.',
};

void main() {
  test('every test name in lib/, with or without a path, is a file', () {
    // A name written without a directory is still a claim. frame_solver named
    // frame_hand_calculation_test.dart, which was never written, and a guard
    // that only looked for 'test/' missed it.
    final bare = RegExp(r'(?<![A-Za-z0-9_/])([A-Za-z0-9_]+_test\.dart)');
    final known = <String>{
      for (final e in Directory('test').listSync(recursive: true))
        if (e is File) e.path.split('/').last,
    };
    final unknown = <String, List<String>>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      for (final m in bare.allMatches(entity.readAsStringSync())) {
        final name = m[1]!;
        if (known.contains(name)) continue;
        unknown.putIfAbsent(name, () => []).add(entity.path);
      }
    }
    expect(unknown, isEmpty,
        reason: 'lib/ names test files that do not exist anywhere under test/: '
            '${unknown.entries.map((e) => '${e.key} in ${e.value.join(', ')}').join('; ')}');
  });

  test('every test path named in lib/ is a file that exists', () {
    final pattern = RegExp(r'test/[A-Za-z0-9_/]+\.dart');
    final named = <String, List<String>>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final text = entity.readAsStringSync();
      for (final m in pattern.allMatches(text)) {
        named.putIfAbsent(m[0]!, () => []).add(entity.path);
      }
    }

    // The guard is worthless if the scan stops finding anything.
    expect(named, isNotEmpty, reason: 'no test path found under lib/ at all');

    final missing = <String, List<String>>{};
    for (final entry in named.entries) {
      if (_namedAsMissing.containsKey(entry.key)) continue;
      if (!File(entry.key).existsSync()) missing[entry.key] = entry.value;
    }

    expect(
      missing,
      isEmpty,
      reason: 'lib/ names test files that are not in the tree: '
          '${missing.entries.map((e) => '${e.key} in ${e.value.join(', ')}').join('; ')}',
    );
  });

  test('a path in the missing list is still missing, or the list is stale', () {
    // If one of these gets written, the exception has to go, and this fails
    // until it does.
    for (final path in _namedAsMissing.keys) {
      expect(File(path).existsSync(), isFalse,
          reason: '$path now exists: drop it from _namedAsMissing');
    }
  });
}
