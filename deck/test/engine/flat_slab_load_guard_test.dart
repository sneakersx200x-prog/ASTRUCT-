// A load the engineer has not entered is not a zero.
//
// `flat_slab.dart` carried `(dead ?? 0) * 1.4 + (live ?? 0) * 1.6` as the total
// factored load W. Nothing read that variable - the static moment takes its own
// terms and is gated on the six conditions of 6-2-5-6, and the punching force
// comes from the column reaction - so the defect was not a wrong number on
// screen. It was a number that would be taken by the next person who needs W,
// and a live load of zero on a slab that carries people.
//
// Two guards here: the behaviour (a missing load leaves the moment not
// computed, with its reason) and the shape (no `?? 0` on a load anywhere in the
// slab engines, so the next one cannot be written).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/flat_slab.dart';
import 'package:astruct/engine/results/check.dart';

FlatSlabInput _input({
  double? live = 3.0,
  double? dead = 5.0,
  double reaction = 300,
}) => FlatSlabInput(
  spanXM: 6,
  spanYM: 5,
  thicknessMm: 200,
  coverMm: 25,
  barDiaMm: 12,
  columnXmm: 400,
  columnYmm: 400,
  columnReactionKn: reaction,
  fcu: 30,
  fy: 420,
  panelsX: 3,
  panelsY: 3,
  liveLoadKnm2: live,
  deadLoadKnm2: dead,
  // The other conditions of 6-2-5-6, so the control below is gated by the load
  // and not by a condition this test forgot to enter.
  adjacentSpanDiff: 0.05,
  nonAdjacentSpanDiff: 0.05,
  edgeBayM: 4,
  interiorBayM: 5,
);

void main() {
  test('no live load: the moment is not computed, and the row says why', () {
    final r = flatSlabDesign(_input(live: null));

    expect(
      r.staticMomentXKnm,
      isNull,
      reason: 'a slab with no live load has no static moment to print',
    );
    expect(r.staticMomentYKnm, isNull);

    final condition = r.checks.firstWhere(
      (Check c) => c.nameKey.startsWith('condition 3'),
    );
    expect(
      condition.verdict,
      CheckVerdict.notComputed,
      reason: 'condition 3 is live against dead, and one of them is missing',
    );

    final moment = r.checks.firstWhere(
      (Check c) => c.nameKey == 'static moment',
    );
    expect(moment.verdict, CheckVerdict.notComputed);
    expect(moment.value, isNull, reason: 'a not-computed row carries no number');
    expect(moment.noteEn, contains('not computed'));
  });

  test('the same panel with a live load does compute the moment', () {
    // The control: the guard above is the load, not something else in the input.
    final r = flatSlabDesign(_input());
    expect(r.staticMomentXKnm, isNotNull);
    final moment = r.checks.firstWhere(
      (Check c) => c.nameKey == 'static moment',
    );
    expect(moment.verdict, isNot(CheckVerdict.notComputed));
  });

  test('no live load: no derived punching demand either', () {
    // The punching force is derived from W when no reaction is entered. With W
    // null the derived force is zero, and the row says not computed instead of
    // comparing the perimeter's capacity with 1.4 dead plus self-weight.
    final r = flatSlabDesign(_input(live: null, reaction: 0));
    final punching = r.checks.firstWhere(
      (Check c) => c.nameKey == 'punching',
    );
    expect(punching.verdict, CheckVerdict.notComputed);
    expect(punching.value, isNull);
  });

  test('both loads entered: the demand is derived and the check runs', () {
    final r = flatSlabDesign(_input(reaction: 0));
    final punching = r.checks.firstWhere(
      (Check c) => c.nameKey == 'punching',
    );
    expect(punching.verdict, isNot(CheckVerdict.notComputed));
    expect(punching.value, isNotNull);
    expect(punching.noteEn, contains('the app\'s own demand'));
  });

  test('no load is defaulted to zero anywhere in the slab engines', () {
    // The rule, mechanically: a load that can be null may not be coalesced with
    // 0. The pattern is the one that was there - `(live ?? 0)` - and its
    // siblings, so a new engine cannot re-introduce it under another name.
    final RegExp defaulted = RegExp(
      r'\((?:live|dead|liveLoad\w*|deadLoad\w*|q\w*|load\w*)\s*\?\?\s*0(?:\.0)?\)',
      caseSensitive: false,
    );
    final List<String> found = <String>[];
    for (final FileSystemEntity e in Directory(
      'lib/engine/design/slab',
    ).listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (defaulted.hasMatch(lines[i])) {
          found.add('${e.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      found,
      isEmpty,
      reason:
          'a load the engineer has not entered is not a zero: the slab is then '
          'designed for a load nobody gave it.\n${found.join('\n')}',
    );
  });
}
