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

const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 420,
  // The building is stated: an unstated bracing state is a refusal now, and a
  // refused effective length leaves no row to check.
  brace: BraceState.unbraced,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

(int, int, int, int) _counts(SectionCheck s) {
  var rows = 0, notComputed = 0, pass = 0, fail = 0;
  for (final ColumnGroupResult g in s.groups) {
    if (!g.active) continue;
    for (final ColumnCheck r in columnChecks(
      g,
      lambdaLimit: s.design.config.lambdaLimit,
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
    expect(rows, 144, reason: '24 active groups at six rows each');
    expect(nc, 0);
    expect(fail, 0, reason: 'the loop sizes the section until nothing fails');
    expect(pass, 144);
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
    expect(rows, 144);
    expect(fail, greaterThan(0), reason: 'the point of the path');
    // Steel percentage is the first row that goes: the bars a 300 square needs
    // are more than six per cent of its concrete, and that is a property of the
    // section, not of the load.
    final ColumnGroupResult first = s.groups.firstWhere(
      (ColumnGroupResult g) => g.active,
    );
    final ColumnCheck steel = columnChecks(
      first,
      lambdaLimit: s.design.config.lambdaLimit,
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
