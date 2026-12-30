// The cover is a function of the bar, and the bar is a design output.
//
// The two were never joined: the cover was read once for the default 16, and a
// section the design settled on with 25 was drawn with a cover read for a bar
// it does not use. The loop in the engine reads the cover for the bar the
// design settled on and runs the design again.
//
// A loop that leaves on its first pass in every test is untested code wearing
// the clothes of tested code: these tests force it to run.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

/// 3000 kN against a section capped at 900 mm: no section the loop can reach
/// passes at Ø16 on clear spacing, and Ø25 is the bar that does. The number is
/// measured, not chosen - the probe in this file's commit prints the four bars.
const double _loadKN = 3000;
const double _limitMm = 900;

ColumnsConfig _base() => const ColumnsConfig(
    brace: BraceState.unbraced,
  coverMm: testCoverMm,
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
  maxDimMm: _limitMm,
);

final List<ColumnLocation> _locations = <ColumnLocation>[
  ColumnLocation(
    id: 1,
    xIndex: 0,
    yIndex: 0,
    type: ColumnType.of(1),
    reactionKN: _loadKN,
    deadKN: null,
    baseDeadKN: null,
    mxKNm: _loadKN * 0.15,
    myKNm: _loadKN * 0.15,
  ),
];

ColumnsDesign _designAt(ColumnsConfig c) => ColumnsDesign(c, _locations);

/// The rule table 4-13 applies: the cover is never less than the largest bar
/// in the section. 0 is the loop's "no bar chosen yet" pass.
ColumnsConfig _coverForBar(double largestBarMm) {
  final double bar = largestBarMm == 0 ? ColumnsConfig.defaultBarDiaMm : largestBarMm;
  return _base().withCover(coverMm: math.max(testCoverMm, bar), coverBarMm: bar);
}

Set<String> _failing(ColumnsDesign d) => <String>{
  for (final ColumnGroupResult g in d.groups)
    if (g.active)
      // Not null here: this fixture states the bracing, and a design with
      // no stated bracing carries no groups at all - so a group in hand is
      // a group whose cap was read.
      for (final ColumnCheck r in columnChecks(g, lambdaLimit: d.config.lambdaLimit!))
        if (r.verdict == CheckVerdict.fail) r.id,
};

void main() {
  test('the bar the section needs is chosen above the configured one', () {
    // The half that has to hold before the loop can mean anything: this load
    // and this limit really do take the design off the configured Ø16.
    final ColumnsDesign atSixteen = _designAt(_coverForBar(0));
    expect(atSixteen.largestBarDiaMm!, greaterThan(16),
        reason: 'the case does not force a bar choice, so it tests nothing');
  });

  test('the loop reads the cover for the bar it settled on, and settles', () {
    final ColumnsDesign d = designWithCoverForItsBar(
      designAt: _designAt,
      configFor: _coverForBar,
    );
    final double chosen = d.largestBarDiaMm!;
    // The second pass ran: the config the design came back with carries the
    // cover read for the bar it chose, not the one it started at.
    expect(d.config.coverBarMm, chosen);
    expect(d.config.coverMm, greaterThanOrEqualTo(chosen));
    expect(d.config.coverBarMm, isNot(ColumnsConfig.defaultBarDiaMm));
    // And the row that would have said "this cover was read for another bar"
    // is not there, because it no longer is.
    expect(_failing(d).contains('bar_cover'), isFalse);
  });

  test('a loop that never settles leaves the row failing, and says so', () {
    // A config builder that ignores the bar it is handed: every pass hands back
    // a cover read for Ø16 and the design keeps choosing above it. This is the
    // "did not settle" case, and it has to print a failing row rather than the
    // last number in silence.
    final ColumnsDesign d = designWithCoverForItsBar(
      designAt: _designAt,
      configFor: (double _) => _coverForBar(0),
    );
    expect(d.largestBarDiaMm!, greaterThan(d.config.coverBarMm));
    expect(_failing(d).contains('bar_cover'), isTrue);
    final ColumnCheck row = columnChecks(
      d.groups.firstWhere((ColumnGroupResult g) => g.active),
      lambdaLimit: d.config.lambdaLimit!,
    ).firstWhere((ColumnCheck r) => r.id == 'bar_cover');
    expect(row.verdict, CheckVerdict.fail);
    expect(row.noteArgs.single, d.largestBarDiaMm!.toStringAsFixed(0));
  });
}
