// The wall's verdicts in the one shape a screen reads.
//
// The walls were the last family whose verdicts were sentences: 'OK 0.15 (Eq
// 6-56, p 6-61)', 'FAIL ...', 'REVIEW: ...' in a string, which no screen can
// filter, count, or put a `blocks` on. These tests hold the conversion to the
// two things that matter: every row carries a state and a source, and the extra
// M-N analysis sits BESIDE clause 6-56 rather than covering it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

const _config = WallConfig(
  fcu: 25,
  fy: 400,
  fcd: 12.5,
  dc: 16,
  dcs: 8,
  ka: 0.85,
  cbd: 1.0,
  cover: 25,
);

WallInput _wall({
  double rho = 0.3,
  double pu = 500,
  double m = 0,
  double? endBars = 16,
  int? endCount = 4,
}) => WallInput(
  id: 'W1',
  t: 200,
  length: 3000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  qU: 20,
  exposureSection: ExposureSection.second,
  fireMin: 0,
  rhoPct: rho,
  puKn: pu,
  m2Knm: m,
  m1Knm: m,
  k: 1.0,
  seismicWall: false,
  huMm: 2700,
  endBarCount: endCount,
  endBarDiaMm: endBars,
);

Check _row(WallDesign d, String id) =>
    d.checks.firstWhere((c) => c.id == id, orElse: () => throw StateError('no $id'));

void main() {
  group('every row is a check with a state and a source', () {
    test('the ids are unique and none is unnamed', () {
      final d = designWall(_wall(), _config);
      expect(d.checks, isNotEmpty);
      final ids = d.checks.map((c) => c.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final c in d.checks) {
        expect(c.nameKey.trim(), isNotEmpty);
        expect(c.elementId, 'walls');
      }
    });

    test('a clause row is a code source, the extra analysis is not', () {
      final d = designWall(_wall(), _config);
      expect(_row(d, 'axial_6_56').source.kind, SourceKind.code);
      expect(_row(d, 'axial_6_56').source.page, '6-61');
      // The M-N row is a method: it is not a clause of the code, and the row
      // says so in its own source rather than borrowing 6-56's authority.
      expect(_row(d, 'mn_interaction').source.kind, SourceKind.method);
      expect(_row(d, 'mn_interaction').evidence, CheckEvidence.calculation);
    });
  });

  group('the seven states are used, not collapsed into two', () {
    test('each steel row measures its own quantity, and says which', () {
      final d = designWall(_wall(), _config);
      // 6-8-3-3-1 (أ) is not a row on this wall: its 0.25 % floor is 1500 mm2
      // and 6-5 asks 2400, so the floor is not what decides and a grey row on
      // every wall is a row a reader learns to skip. The floor rides in
      // steel_min's sentence instead, with the number it asks for.
      expect(
        d.checks.where((Check c) => c.id == 'seismic_vertical'),
        isEmpty,
      );
      expect(_row(d, 'steel_min').noteEn, contains('seismic floor of 6-8-3-3-1'));
      expect(_row(d, 'steel_min').noteEn, contains('1500'));
      expect(_row(d, 'steel_min').noteEn, contains('6-5 governs'));
      // The total row carries the steel the drawing carries on both faces plus
      // the concentrated steel at both ends. The bars are phi 10 at 175:
      // 78.54 x 1000/175 = 448.8 mm2/m a face, 1346.4 over the 3 m length,
      // 2692.8 both faces, and 2692.8 + 1608.5 = 4301.3 mm2 against the
      // Table 6-14 row of 2400 mm2. It passes on the total, which is the
      // quantity 6-5-2-2-1-1 asks about. Measuring the ratio the engineer typed
      // instead of the bars was the defect this row carried: at rho 0.3 % the
      // ratio is 1800 and the bars carry 2692.8.
      expect(_row(d, 'steel_min').value, closeTo(4301.3, 0.1));
      expect(_row(d, 'steel_min').verdict, CheckVerdict.pass);
      // 6-56 is still inside: 500 kN against a 3969 kN capacity.
      expect(_row(d, 'axial_6_56').verdict, CheckVerdict.pass);
    });

    test('the total row judges the number it prints', () {
      // rho 0.25 % of 200 x 3000 is 1500 mm2, and the Table 6-14 row asks
      // 0.40 % of Ac = 2400 mm2. The row measures the steel the drawing
      // carries and not the ratio: phi 10 at 175 is 448.8 mm2/m a face,
      // 1346.4 over the 3 m length, 2692.8 both faces, which is above the 2400
      // the clause asks - so PASS, and the number in the note is the number
      // judged. It used to compare the ratio 1500 against the local 0.50 % of
      // A_creq figure (343 mm2 here) while printing 2400 beside it: a green
      // tick over a 900 mm2 shortfall, with its own note reading
      // "1500 against 2400".
      final d = designWall(_wall(rho: 0.25, endCount: null, endBars: null), _config);
      final row = _row(d, 'steel_min');
      expect(row.limit, closeTo(2400, 1e-6));
      expect(row.value, closeTo(2692.8, 0.1));
      expect(row.verdict, CheckVerdict.pass);
      // The ties are not applicable rather than a pass: the clause's condition
      // is not present (1800 is not over 1 % of 600000).
      expect(_row(d, 'seismic_ties').verdict, CheckVerdict.notApplicable);
      // The concentrated steel is now computed, and on a wall that is not part
      // of the seismic resisting system the clause does not apply.
      expect(_row(d, 'seismic_concentrated').verdict, CheckVerdict.notApplicable);
      expect(_row(d, 'seismic_concentrated').source.kind, SourceKind.code);
    });

    test('a wall with no load is not designed, and borrows no row', () {
      // Pu and M are both zero: the wall has not been loaded, so it has not
      // been designed. It is not in tension either - nothing in it is in
      // tension - and it must not borrow the tension row's 0.80 % or any other
      // row's verdict. The rows say so and stop.
      final d = designWall(_wall(pu: 0, m: 0), _config);
      expect(_row(d, 'steel_min').verdict, CheckVerdict.notComputed);
      expect(_row(d, 'steel_min').noteEn, contains('no load on this wall'));
      expect(_row(d, 'steel_min').noteEn, isNot(contains('tension')));
      expect(_row(d, 'steel_min').noteEn, isNot(contains('compression')));
      expect(
        _row(d, 'total_vertical_floor_6_5').verdict,
        CheckVerdict.notComputed,
      );
      expect(
        _row(d, 'total_vertical_floor_6_5').noteEn,
        contains('no load on this wall'),
      );
    });

    test('a wall with nothing entered is not computed and says what it waits on', () {
      const empty = WallInput(id: 'W9', t: 200, length: 3000, height: 3000);
      final d = designWall(empty, _config);
      final row = _row(d, 'vertical_bar_diameter');
      expect(row.verdict, CheckVerdict.notComputed);
      expect(row.hasFillIn, isTrue);
      expect(_row(d, 'axial_6_56').verdict, CheckVerdict.notComputed);
    });
  });

  group('the M-N analysis sits beside 6-56, not over it', () {
    test('a wall inside 6-56 and outside the diagram shows both', () {
      // 500 kN is well inside the 3969 kN of Eq 6-56, and 1600 kN.m is outside
      // the interaction diagram: the 6-56 row passes and the M-N row fails, and
      // both are in the list. Either covering for the other is the failure this
      // holds against.
      final d = designWall(_wall(m: 1600), _config);
      final axial = _row(d, 'axial_6_56');
      final mn = _row(d, 'mn_interaction');
      expect(axial.verdict, CheckVerdict.pass);
      expect(mn.verdict, CheckVerdict.fail);
      expect(mn.value, greaterThan(1.0));
      expect(mn.noteEn, contains('not a clause'));
    });

    test('the diagram is fed by the bar the wall is detailed with', () {
      // The same moment on more vertical steel is a lower demand: 1 % of the
      // section instead of 0.30 %. A row fed by the 16 mm default would not
      // move with the wall's own steel at all.
      final light = _row(designWall(_wall(m: 900), _config), 'mn_interaction');
      final heavy =
          _row(designWall(_wall(m: 900, rho: 1.0), _config), 'mn_interaction');
      expect(heavy.value!, lessThan(light.value!));
      expect(light.noteEn, contains('T10'));
    });
  });

  // A row that is a condition on another element prints on the card and does
  // not decide the wall. The tie beam of cl 6-8-3-7 waits for six fields that
  // are not this wall's, and before this the wall's own card said «not
  // computed» over twenty rows that all read «pass»: one number cannot say
  // both, so the beam has its own card and the wall keeps its verdict.
  group('a row about another element does not decide this one', () {
    test('the tie-beam row is marked, and it is the only one', () {
      final d = designWall(_wall(), _config);
      final marked = d.checks.where((c) => c.otherElement).toList();
      expect(marked.map((c) => c.id).toList(), <String>['coupling_beams']);
    });

    test('the wall passes while the tie beam still waits for a field', () {
      final d = designWall(_wall(), _config);
      final coupling = _row(d, 'coupling_beams');
      expect(coupling.verdict, CheckVerdict.notComputed);
      // This wall's own rows carry a review (the M-N row sits beside 6-56 and
      // says so), so the wall reads review - and not the notComputed the beam
      // is in. The point of the test is the second half: the beam's state did
      // not become the wall's.
      expect(d.verdict, CheckVerdict.review);
    });

    test('a failing row of the wall still fails the wall', () {
      // The same wall, given a load it cannot carry: the verdict follows its
      // own rows, so this is the check that the exclusion did not neuter it.
      final d = designWall(_wall(pu: 4000), _config);
      expect(d.checks.any((c) => c.verdict == CheckVerdict.fail), isTrue);
      expect(d.verdict, CheckVerdict.fail);
    });
  });
}
