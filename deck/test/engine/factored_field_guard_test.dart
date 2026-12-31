// A field that says "factored" and is not multiplied is a number read as the
// design load while it is 68 per cent of it.
//
// That is what the portal frame did: two fields documented as "the factored
// line loads", and a getter that added them as the service sum. Nothing failed,
// because nothing was looking at the pair - the comment was the only thing that
// said "factored" and no test reads comments.
//
// This guard reads them. It does not try to understand the engine: it looks for
// the one shape that lied - a bare sum of two load fields in a file that calls
// its loads factored - and it fails on it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The load fields a bare sum would be made of: two names ending in KNm, KN or
/// kNm, added with nothing between them.
final RegExp _bareSum = RegExp(r'=>\s*[A-Za-z_][A-Za-z0-9_]*KNm?\s*\+\s*[A-Za-z_][A-Za-z0-9_]*KNm?');

/// A line that claims the field is already factored.
final RegExp _factoredClaim = RegExp(r'factored', caseSensitive: false);

void main() {
  test('no engine file sums its loads bare while calling them factored', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e
        in Directory('lib/engine').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String source = e.readAsStringSync();
      if (!_factoredClaim.hasMatch(source)) continue;
      for (final RegExpMatch m in _bareSum.allMatches(source)) {
        final int line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
        offenders.add('${e.path}:$line: ${m.group(0)!.trim()}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'a file that calls its loads factored is summing them as they '
            'are: the factors are missing where the load is built');
  });

  test('the frame takes its load from the combination engine, not a factor', () {
    final String source =
        File('lib/engine/design/frame/portal_frame_engine.dart').readAsStringSync();
    expect(source, contains('governingGravityCombination('),
        reason: 'the one source of the gravity factors is the combination '
            'engine the building path reads');
    // A second copy of 1.40/1.60 in this file is the defect the guard is for:
    // two factors are two answers to one question.
    expect(source, isNot(contains('kFrameDeadFactor')));
    expect(source, isNot(contains('kFrameLiveFactor')));
    expect(source, isNot(contains('1.40 *')), reason: 'a factor written here');
  });
}
