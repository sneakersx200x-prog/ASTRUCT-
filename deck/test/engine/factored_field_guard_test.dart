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
///
/// `unfactored` is the opposite claim, and matching it turned this guard into a
/// false alarm: `frame3_for_model.dart` says five times that its lines are
/// unfactored, and the bare sum it was flagged for is a lateral split - the
/// walls' share plus the columns' share of one seismic force, printed on the
/// page and read by no design. A guard that fires on a file for saying the
/// right thing is a guard that gets switched off.
final RegExp _factoredClaim = RegExp(r'(?<!un)factored', caseSensitive: false);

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

  test('the claim the guard reads is "factored", not "unfactored"', () {
    // The two sentences this guard has to tell apart, on the source it reads:
    // one says the load is factored and sums it bare, the other says it is not.
    const String claimsFactored =
        '/// the factored line loads\ndouble get total => wallKN + columnKN;';
    const String saysUnfactored =
        '/// the unfactored dead and live\ndouble get total => wallKN + columnKN;';
    expect(_factoredClaim.hasMatch(claimsFactored), isTrue,
        reason: 'a file that claims factored loads is the one this guard is for');
    expect(_factoredClaim.hasMatch(saysUnfactored), isFalse,
        reason: 'a file that says its loads are unfactored is not claiming the '
            'factors are in, and flagging it is a false alarm');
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
