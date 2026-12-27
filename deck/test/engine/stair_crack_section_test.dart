// The crack-width row: the section is an input, and the row names what is
// missing instead of assuming either.
//
// The exposure section of table 4-11 (p.4-68) sets w_max. It is not the cover
// class of tables 2-1 to 2-3 - the cover class decides the cover, this one
// decides the crack limit - and lib/crack_width.dart refuses to read one across
// to the other.
//
// With no section the row says so. With a section the row still cannot run, and
// says why: the cracked-section steel stress needs Ec, and the app has no source
// for Ec anywhere (the beam module refuses for the same reason). The missing
// input is named; no default is invented for either.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

StairDetail _detail(StairInput base) => StairDetailer.detail(
  spaceInput: const StairSpaceInput(),
  base: base,
  space: StairSpaceSolver.solve(const StairSpaceInput()),
);

void main() {
  test('no section: the row names the section, not a width', () {
    final d = _detail(const StairInput(fy: 400, fcu: 30, coverMm: 20));
    final row = d.checks.firstWhere((c) => c.name == 'Crack width');
    expect(row.passes, isFalse);
    expect(row.detail, contains('NOT CALCULATED'));
    expect(row.detail, contains('table 4-11'));
    expect(row.detail, contains('cannot be read across'));
    expect(row.detail, isNot(contains('mm2/m')));
    print(row.detail);
  });

  test("a section set: the width is computed on the code's Ec", () {
    // This test used to assert that the row named Ec as a missing input. Ec is
    // not a missing input: it is Eq [2-1] on printed 2-23 (4400 sqrt f_cu), and
    // the row now prints the width on it. The old expectation is recorded here
    // so nobody restores a check that refuses a number the code gives.
    final d = _detail(
      const StairInput(
        fy: 400,
        fcu: 30,
        coverMm: 20,
        exposureSection: ExposureSection.second,
      ),
    );
    final row = d.checks.firstWhere((c) => c.name == 'Crack width');
    expect(row.detail, contains('section 2 of table 4-11'));
    expect(row.detail, contains('w_max = 0.20 mm'));
    expect(row.detail, contains('Ec = 24100 N/mm2'));
    // And the steel modulus, which is the other half of n = E_s / E_c: the row
    // says which E_s the width was computed on, with the page it was read from.
    expect(row.detail, contains('E_s = 200000 N/mm2'));
    expect(row.detail, contains('fig (4-1), p.4-1, PDF 82'));
    expect(row.detail, contains('Eq [2-1]'));
    expect(row.detail, isNot(contains('missing input')));
    print(row.detail);
  });

  test('the section survives the project file', () {
    const input = StairInput(
      fy: 400,
      fcu: 30,
      coverMm: 20,
      exposureSection: ExposureSection.third,
    );
    final back = StairInput.fromJson(input.toJson());
    expect(back.exposureSection, ExposureSection.third);
    // And a project saved without one comes back without one, not with a
    // default section.
    final none = StairInput.fromJson(
      const StairInput(fy: 400, fcu: 30, coverMm: 20).toJson(),
    );
    expect(none.exposureSection, isNull);
  });
}
