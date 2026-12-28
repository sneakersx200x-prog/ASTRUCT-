// Shear in the flight: the clause, the equation, the four assumptions, and the
// honest answer about what this check can and cannot catch.
//
// Read off the print:
//   printed 4-25 (PDF 105), 4-2-2-2 'Slabs and Footings': a slab is designed on
//     the basis that the concrete alone resists the shear, per Eq [4-29] -
//     there is no shear reinforcement in a slab to count.
//   printed 4-19 (PDF 99), 4-2-2-1-3: q_cu(uncracked) = 0.16 sqrt(f_cu/gamma_c)
//     N/mm2, Eq [4-29].
//   printed 4-20 (PDF 100), fig (4-9): the critical section is d/2 from the face
//     of the support.
// Nothing in 4-2-2 is written for an inclined member. The four assumptions that
// fills are printed on the check's own line (kStairShearAssumptions) and are
// this app's, not the code's.
//
// The margin is the finding: on any stair that meets the app's own minimum
// thickness, the concrete's 0.16 sqrt(f_cu/gamma_c) is several times the shear
// the flight actually carries. The check cannot fail on a realistic stair, and
// saying so is part of the check: the minimum thickness is what protects, and
// this row is the record of the number. It fails when the section is pushed
// under that minimum, and then it names the waist that would pass.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_shear.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

StairDetail _detail(StairInput base) => StairDetailer.detail(
  spaceInput: const StairSpaceInput(),
  base: base,
  space: StairSpaceSolver.solve(
    const StairSpaceInput(),
    project: stairProjectAtStoreyHeightMm(3000),
  ),
);

void main() {
  test('the equation is Eq [4-29] on printed 4-19', () {
    // 0.16 sqrt(30/1.5) = 0.16 x 4.472 = 0.7155 N/mm2.
    expect(stairQcuNmm2(fcu: 30), closeTo(0.7155, 1e-4));
    // 0.16 sqrt(25/1.5) = 0.6532.
    expect(stairQcuNmm2(fcu: 25), closeTo(0.6532, 1e-4));
  });

  test('the flight passes, and the row prints both stresses', () {
    final d = _detail(const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 30, coverMm: 20));
    final row = d.checks.firstWhere((c) => c.name == 'Shear in the flight');
    expect(row.passes, isTrue);
    expect(row.tag, StairTag.codeVerified);
    // The demand and the capacity are both in the line, with their page.
    expect(row.detail, contains('q_u ='));
    expect(row.detail, contains('q_cu ='));
    expect(row.detail, contains('Eq [4-29] on 4-19'));
    expect(row.detail, contains('4-2-2-2 on 4-25'));
    // The four assumptions are on the line, not only in the module.
    expect(row.detail, contains('inclined axis'));
    expect(row.detail, contains('d/2 from the landing face'));
    expect(row.detail, contains('V = R cos(slope)'));
    expect(row.detail, contains('no concentrated load'));
    expect(row.source, contains('No clause covers an inclined member'));
    print(row.detail);
  });

  test('the check fails when the section is pushed under the minimum', () {
    // A 60 mm waist carrying 20 kN/m2 of factored load: q_u = 0.787 against
    // q_cu = 0.716. A check that cannot fail is not a check, so this is the
    // case that proves it bites.
    final r = stairShearCheck(
      wuKnm2: 20,
      spanM: 3.15,
      slopeDeg: 31,
      designThicknessMm: 60,
      coverMm: 20,
      barMm: 12,
      fcu: 30,
      cantilever: false,
    );
    expect(r.state, StairShearState.fails);
    expect(r.quNmm2, closeTo(0.787, 0.002));
    expect(r.qcuNmm2, closeTo(0.7155, 1e-4));
    expect(r.requiredThicknessMm, isNotNull);
    expect(r.requiredThicknessMm, greaterThan(60));
    expect(r.verdict, contains('FAIL'));
    // The line says what moves: the thickness, not shear links.
    expect(r.verdict, contains('a waist of'));
    expect(r.verdict, contains('not shear links'));
    print(r.verdict);
  });

  test('the margin on a stair that meets the minimum, stated as a number', () {
    // The app's own minimum for this flight is span/30 = 3150/30 = 105 mm. At
    // that thickness the concrete carries 0.716 N/mm2 and the flight carries
    // about 0.20 at a realistic 12 kN/m2: a factor of 3.6. The load at which the
    // concrete would give out is printed below - several times the heaviest
    // stair load a building puts on a flight. So on a real stair this check
    // records, it does not govern - and the minimum thickness is what protects.
    final realistic = stairShearCheck(
      wuKnm2: 12,
      spanM: 3.15,
      slopeDeg: 31,
      designThicknessMm: 105,
      coverMm: 20,
      barMm: 12,
      fcu: 30,
      cantilever: false,
    );
    expect(realistic.state, StairShearState.passes);
    final factor = realistic.qcuNmm2! / realistic.quNmm2!;
    expect(factor, greaterThan(3.5));
    var failing = 0.0;
    for (var wu = 12.0; wu <= 80; wu += 1) {
      final r = stairShearCheck(
        wuKnm2: wu,
        spanM: 3.15,
        slopeDeg: 31,
        designThicknessMm: 105,
        coverMm: 20,
        barMm: 12,
        fcu: 30,
        cantilever: false,
      );
      if (!r.passes) {
        failing = wu;
        break;
      }
    }
    expect(failing, greaterThan(40));
    print(
      'at the minimum waist of 105 mm the concrete is '
      '${factor.toStringAsFixed(1)}x the demand at 12 kN/m2, and the first '
      'failing load is ${failing.toStringAsFixed(0)} kN/m2',
    );
  });

  test('no grade is a refusal by name, not a pass and not a zero', () {
    final r = stairShearCheck(
      wuKnm2: 12,
      spanM: 3.15,
      slopeDeg: 31,
      designThicknessMm: 150,
      coverMm: 20,
      barMm: 12,
      fcu: null,
      cantilever: false,
    );
    expect(r.state, StairShearState.notCalculated);
    expect(r.quNmm2, isNull);
    expect(r.verdict, contains('NOT CALCULATED'));
    expect(r.reason, contains('fcu'));
  });

  test('a cantilever takes the whole load at the support, not half', () {
    final simple = stairShearCheck(
      wuKnm2: 12,
      spanM: 3.15,
      slopeDeg: 31,
      designThicknessMm: 150,
      coverMm: 20,
      barMm: 12,
      fcu: 30,
      cantilever: false,
    );
    final cantilever = stairShearCheck(
      wuKnm2: 12,
      spanM: 3.15,
      slopeDeg: 31,
      designThicknessMm: 150,
      coverMm: 20,
      barMm: 12,
      fcu: 30,
      cantilever: true,
    );
    expect(cantilever.demandKn, greaterThan(simple.demandKn! * 1.9));
  });

  test('the sheet says the stair is not checked for seismic, with the page', () {
    // ECP 6-8-1-1 on printed 6-78 lists the seismic-resisting elements as
    // beams, columns, frames and shear walls. A stair is none of them, and no
    // clause in 6-8 gives a stair a design force. The note says so in words: a
    // silent sheet reads as a checked one.
    final d = _detail(const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 30, coverMm: 20));
    final note = d.notes.firstWhere((n) => n.startsWith('SEISMIC'));
    expect(note, contains('not checked for seismic action'));
    expect(note, contains('6-8-1-1'));
    expect(note, contains('printed 6-78'));
    expect(note, contains('movement joint'));
    print(note);
  });
}
