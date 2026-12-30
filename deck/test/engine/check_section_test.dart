// The other question: does the section the engineer drew hold?
//
// The engine designs, and a design's own rows all pass because it grew the
// section until they did. A page of green is therefore not evidence, and the
// engineer who arrives with a 300 x 300 drawn by hand has nothing to read. This
// is that path, and the numbers are the engine's at his section.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

const ColumnsConfig _config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

/// The rows that are neither a pass nor a failure, by name and by how close to
/// their limit they sit. `verdictAgainst` calls a row `review` from 0.95 of its
/// limit, and a review is not a failure: it is a number the engineer reads
/// twice. Naming them here is what stops a fifth one - or a ratio that drifts
/// into a failure - from disappearing inside a count.
List<(String, String, double)> _reviewRows(SectionCheck s) {
  final List<(String, String, double)> out = <(String, String, double)>[];
  for (final ColumnGroupResult g in s.groups) {
    if (!g.active) continue;
    for (final ColumnCheck r in columnChecks(
      g,
      // Not null here: this fixture states the bracing, and a design with
      // no stated bracing carries no groups at all - so a group in hand is
      // a group whose cap was read.
      lambdaLimit: s.design.config.lambdaLimit!,
    )) {
      if (r.verdict != CheckVerdict.review) continue;
      final double? v = r.value;
      final double? l = r.limit;
      out.add((g.code, r.id, v == null || l == null || l == 0 ? 0 : v / l));
    }
  }
  return out;
}

(int, int, int, int) _counts(SectionCheck s) {
  var rows = 0, notComputed = 0, pass = 0, fail = 0;
  for (final ColumnGroupResult g in s.groups) {
    if (!g.active) continue;
    for (final ColumnCheck r in columnChecks(
      g,
      lambdaLimit: s.design.config.lambdaLimit!,
    )) {
      rows++;
      if (r.verdict == CheckVerdict.notComputed) notComputed++;
      if (r.verdict == CheckVerdict.pass) pass++;
      if (r.verdict == CheckVerdict.fail) fail++;
    }
  }
  return (rows, notComputed, pass, fail);
}

void main() {
  tearDown(clearLanguageOverride);

  test('the engine designs a section that passes every row it prints', () {
    final SectionCheck s = checkSection(
      bMm: 450,
      hMm: 450,
      config: _config,
      designWith: (Map<String, double> ov) => workbookReferenceDesign(_config, ov),
    );
    final (int rows, int nc, int pass, int fail) = _counts(s);
    expect(rows, 168, reason: '24 active groups at seven rows each');
    // The three that carry the guard: nothing failed, nothing was skipped, and
    // the row count did not shrink. A pass count on its own can be lowered by
    // turning a failure into a review, and these two cannot.
    expect(fail, 0, reason: 'the loop sizes the section until nothing fails');
    expect(nc, 0, reason: 'every row had the inputs it needed to be compared');
    // Six rows are inside their limit but inside the review band of
    // `verdictAgainst` (0.95 of the limit), so they read "review", not "pass".
    // They were passes when this test was written and the numbers moved under
    // them - measured on ef6739fd6, b5939172c, b1e40de24 and 0d7a2b40b, all
    // before the commit that made them move - so 144 is the number that is now
    // wrong, not the design. Named, so a seventh review or a ratio that drifts
    // fails here instead of hiding in the count.
    //
    // Four to six in 8f455a8: the axial row divided `g.puKN` (the group load,
    // not magnified) while `axialUtil` divides `pd` (the same load magnified
    // for slenderness and for the accidental eccentricity). So a column could
    // print Util 1.00 in its own row and a green 0.90 in its axial row, and
    // eight of the twenty-four axial rows on the reference building were
    // reviews that the row never showed. C9-G1 and C16-G1 are two of them:
    // 2897.128 / 2997.733 = 0.9664 on the magnified demand. They were not
    // under-designed before and they are not under-designed now; the row was
    // printing the wrong demand, and a green row that should have been amber is
    // the defect this list exists to catch.
    final List<(String, String, double)> review = _reviewRows(s);
    // The band is 0.95 and it stays 0.95: the count that grew is the
    // information, not a number to bring back down.
    //
    // Six rows here until a9a6991 ("a group is designed on its own end moment,
    // not half of it", 30 Dec 2026): `spaceColumnMoments` already distributes a
    // joint's moment over the members that meet there, so halving it again for
    // the lower groups sized them on half the moment they carry. The moment the
    // design uses is now the location's own - measured on C1-G1: mx 62.508,
    // my 100.329 kNm, and the design's mdX/mdY are the same two numbers - and
    // the check compares the biaxial equivalent, mEqY = mdY + beta*(h/b)*mdX =
    // 150.335 with beta 0.8 on a square section. One share, once: the check's
    // larger moment is the equivalent one, not the share applied twice.
    //
    // So eight axial rows moved into the band because their demand grew, and
    // the row count did not change (168). Each row's ratio is named, because a
    // count hides which row drifted and how far.
    expect(
      review.map((r) => '${r.$1}/${r.$2}').toList(),
      <String>[
        'C1-G1/axial',
        'C1-G2/bending_y',
        'C3-G1/axial',
        'C3-G2/bending_y',
        'C8-G1/axial',
        'C9-G1/axial',
        'C10-G1/axial',
        'C15-G1/axial',
        'C16-G1/axial',
        'C17-G1/axial',
        'C22-G1/axial',
        'C22-G2/bending_y',
        'C24-G1/axial',
        'C24-G2/bending_y',
      ],
      reason: 'the rows in the review band, by name',
    );
    const Map<String, double> at = <String, double>{
      'C1-G1/axial': 0.9688,
      'C1-G2/bending_y': 0.9524,
      'C3-G1/axial': 0.9688,
      'C3-G2/bending_y': 0.9524,
      'C8-G1/axial': 0.9631,
      'C9-G1/axial': 0.9664,
      'C10-G1/axial': 0.9631,
      'C15-G1/axial': 0.9631,
      'C16-G1/axial': 0.9664,
      'C17-G1/axial': 0.9631,
      'C22-G1/axial': 0.9688,
      'C22-G2/bending_y': 0.9524,
      'C24-G1/axial': 0.9688,
      'C24-G2/bending_y': 0.9524,
    };
    for (final (String group, String id, double ratio) in review) {
      final double want = at['$group/$id']!;
      expect(ratio, closeTo(want, 0.001),
          reason: '$group $id sits at ${(want * 100).toStringAsFixed(1)}% of '
              'its limit, inside the band');
    }
    expect(pass, 154, reason: 'the 168 rows less the fourteen in the review band');
  });

  test('the minimum steel row names the area each limb is a percentage of', () {
    // It printed the minimum in mm2 and the ratio in per cent, on two different
    // areas: 0.79 % of the section built beside a 0.80 % floor that is a
    // percentage of the section required. The row passed and read as a
    // violation. Each limb now prints the area it is a percentage of.
    final SectionCheck s = checkSection(
      bMm: 450,
      hMm: 450,
      config: _config,
      designWith: (Map<String, double> ov) => workbookReferenceDesign(_config, ov),
    );
    final ColumnGroupResult g =
        s.groups.firstWhere((ColumnGroupResult r) => r.code == 'C1-G1');
    final ColumnCheck row = columnChecks(g, lambdaLimit: _config.lambdaLimit!)
        .firstWhere((ColumnCheck r) => r.id == 'steel_min');
    final String note = row.note();
    expect(note, contains((g.bMm * g.hMm).toStringAsFixed(0)),
        reason: 'the section built, which the floor is a percentage of');
    expect(note, contains(g.requiredAreaMm2.toStringAsFixed(0)),
        reason: 'the section required, which the strength limb is a percentage of');
    expect(note, contains('0.60 %'),
        reason: 'the floor as a percentage of the section built');
  });

  test('one failing row is the section\'s verdict, whatever the other rows say',
      () {
    // The aggregate is what makes "the section does not hold" visible: before
    // it, the page printed the rows and no sum. C9-G1's axial load is pushed
    // past what its bar layout can carry and nothing else changes.
    final SectionCheck s = checkSection(
      bMm: 450,
      hMm: 450,
      config: _config,
      designWith: (Map<String, double> ov) => workbookReferenceDesign(
          _config, <String, double>{...ov, 'C9-G1:pu': 4000}),
    );
    expect(s.buildable, isTrue);
    expect(s.verdict, CheckVerdict.fail,
        reason: 'the worst row is the verdict, not a count of green rows');
    final List<
            ({
              String group,
              String id,
              String name,
              CheckVerdict verdict,
              double ratio,
              double? value,
              double? limit,
              String unit
            })>
        failing =
        s.rowsNotPassing.where((r) => r.verdict == CheckVerdict.fail).toList();
    expect(failing, isNotEmpty);
    // The row that goes over is the steel percentage: the load the engineer
    // typed needs 4.17% of the section, past the 4% the page allows. The
    // section-too-small row is beside it and not instead of it: the two say
    // different things about the same section.
    final ({String group, String id, String name, CheckVerdict verdict, double ratio, double? value, double? limit, String unit}) steel =
        failing.firstWhere((r) => r.id == 'steel_pct');
    expect('${steel.group}/${steel.id}', 'C9-G1/steel_pct');
    expect(steel.ratio, greaterThan(1.0));
  });

  test('a 300 square the engineer drew is refused, row by row', () {
    final SectionCheck s = checkSection(
        bMm: 300,
        hMm: 300,
        config: _config,
        designWith: (Map<String, double> ov) =>
            workbookReferenceDesign(_config, ov),
      );
    final (int rows, int nc, int pass, int fail) = _counts(s);
    // The six rows a group carried, plus the section-too-small row on every
    // group the 300 square cannot hold.
    expect(
      rows,
      168 +
          s.groups
              .where((ColumnGroupResult g) => g.active && g.sectionTooSmall)
              .length,
    );
    expect(fail, greaterThan(0), reason: 'the point of the path');
    // Steel percentage is the first row that goes: the bars a 300 square needs
    // are more than six per cent of its concrete, and that is a property of the
    // section, not of the load.
    final ColumnGroupResult first = s.groups.firstWhere(
      (ColumnGroupResult g) => g.active,
    );
    final ColumnCheck steel = columnChecks(
      first,
      lambdaLimit: s.design.config.lambdaLimit!,
    ).firstWhere((ColumnCheck r) => r.id == 'steel_pct');
    expect(steel.verdict, CheckVerdict.fail);
    expect(steel.value!, greaterThan(steel.limit!));
  });

  test('a section that cannot hold a bar says why, with the three numbers', () {
    final SectionCheck s = checkSection(
        bMm: 60,
        hMm: 60,
        config: _config,
        designWith: (Map<String, double> ov) =>
            workbookReferenceDesign(_config, ov),
      );
    expect(s.buildable, isFalse);
    expect(s.groups, isEmpty, reason: 'no rows to read when nothing fits');
    // The refusal is a dictionary key and its numbers travel beside it: the
    // page prints it through trf(), so an Arabic page never shows the English
    // the engine wrote. This asserted a built sentence until the columns work
    // moved the sentence into the dictionary; the three numbers are still here,
    // in refusalArgs, in the order the key's slots take them.
    expect(s.refusal, kSectionTooSmall);
    expect(s.refusalArgs, <String>['25', '82', '60', '60']);
    // The boundary is the geometry, not a taste: 2 x (cover + stirrup) + bar.
    expect(leastBuildableSectionMm(_config), 2 * (25 + 8) + 16);
  });
}
