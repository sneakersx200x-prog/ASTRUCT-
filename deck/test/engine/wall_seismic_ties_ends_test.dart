import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/plate_kernel/src/generators/wall_plate.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';
import 'package:astruct/engine/results/check.dart' show Check, CheckVerdict;
import 'package:astruct/engine/design/walls/walls_for_model.dart';

// 6-8-3-3-2 (ج) and 6-8-3-3-3, both printed p.6-91.
//
// Two rows the engine used to leave as a sentence. The tie row printed the
// diameter the clause asks for and no spacing, so nothing a fixer could set
// out; the concentrated row said in so many words that the clause prints no
// ratio, which is false - 6-8-3-3-3 (ج) prints two of them, 0.2 per cent of the
// gross section inside the critical region and 0.1 per cent outside it, and
// 6-8-3-3-3 (ب) prints the 12 mm bar.

const _cfg = WallConfig(
  fcu: 35,
  fy: 400,
  fcd: 15,
  dc: 16,
  dcs: 8,
  ka: 0.8,
  cbd: 0.85,
  cover: 25,
);

WallInput _wall({
  double rho = 0.25,
  double? qU,
  int? endBarCount,
  double? endBarDiaMm,
  bool? seismic = true,
  List<WallEndJoint> spanJoints = const <WallEndJoint>[],
  double? barDiaMm,
  double? hBarSpacingMm,
}) => WallInput(
  id: 'W1',
  t: 200,
  length: 4000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  rhoPct: rho,
  qU: qU,
  puKn: 200,
  m2Knm: 150,
  m1Knm: 150,
  k: 1,
  seismicWall: seismic,
  endBarCount: endBarCount,
  endBarDiaMm: endBarDiaMm,
  spanJoints: spanJoints,
  barDiaMm: barDiaMm,
  hBarSpacingMm: hBarSpacingMm,
);

/// The sentence with the bidi isolates taken out.
///
/// `\u2066p.6-91\u2069` and `p.6-91` are the same page: the isolate is
/// punctuation for the renderer, so it belongs in the string and not in the
/// comparison. Without this the row read as if it had dropped the page.
String _plain(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '');

Check _row(WallDesign d, String id) =>
    d.checks.firstWhere((Check c) => c.id == id);

void main() {
  test('6-8-3-3-2 (ج): over 1 % the row carries a tie a fixer can set out', () {
    final w = designWall(_wall(rho: 1.2), _cfg);
    // 0.25 x 12 = 3 mm, under the 8 mm floor, so the tie is 8 mm.
    expect(w.seismicTieCheck, startsWith('REQUIRED'));
    expect(w.seismicTieCheck, contains('T8@500'));
    expect(w.seismicTieCheck, contains('4 points per m2'));
    expect(_plain(w.seismicTieCheck), contains('6-8-3-3-2 (ج), p.6-91'));
  });

  test('the tie diameter follows the vertical bar when 0.25 d_b is larger', () {
    final w = designWall(_wall(rho: 1.2), _cfg);
    expect(w.seismic!.tieMinMm, 8.0);
    // The clause's own arithmetic: 0.25 x 32 = 8 mm, equal to the floor.
    expect(w.seismic!.tieFromBar, isFalse);
  });

  test('the tie names the bar the wall is detailed with, not the field', () {
    // No vertical bar typed: the engine sizes the bar the row above already
    // details, 10 mm here. The tie row used to read only the typed diameter and
    // say «0.25 d_b needs the bar» about a wall whose bar the engine had
    // chosen, so the row printed the 8 mm floor while claiming the quarter was
    // unknown.
    final w = designWall(_wall(rho: 1.2), _cfg);
    expect(w.tieDiaMm, 8.0);
    expect(w.seismicTieCheck,
        contains('a quarter of the vertical bar is under it'));
    expect(w.seismicTieCheck, isNot(contains('needs the bar')));
  });

  test('under 1 % there is no tie, and the row says why', () {
    final w = designWall(_wall(rho: 0.25), _cfg);
    expect(w.seismicTieCheck, startsWith('not required'));
    expect(w.seismicTieCheck, contains('1 %'));
  });

  test('6-8-3-3-3 (ج): the ratio is printed, not denied', () {
    final w = designWall(_wall(), _cfg);
    // Ac = 200 x 4000 = 800 000 mm2; 0.2 % = 1600 mm2 at each end, 0.1 % = 800.
    expect(w.seismicConcentratedCheck, isNot(contains('prints no ratio')));
    expect(w.seismicConcentratedCheck, contains('1600'));
    expect(w.seismicConcentratedCheck, contains('800'));
    expect(w.seismicConcentratedCheck, contains('12 mm'));
    expect(w.seismicConcentratedCheck, contains('6-8-3-3-3'));
  });

  test('the ends are computed from the ratio, not asked for', () {
    final w = designWall(_wall(), _cfg);
    // 0.2 % of 800 000 = 1600 mm2 at each end, in 12 mm bars: fifteen a side.
    expect(w.seismicConcentratedCheck, startsWith('OK'));
    expect(w.seismicConcentratedCheck, contains('1696'));
    expect(w.seismicConcentratedCheck, contains('1600'));
  });

  test('eight 16 mm bars at each end pass: 1608 mm2 against 1600', () {
    final w = designWall(_wall(endBarCount: 8, endBarDiaMm: 16), _cfg);
    expect(w.seismicConcentratedCheck, startsWith('OK'));
  });

  test('four 16 mm bars at each end fail at 804, and the number is printed', () {
    final short = designWall(_wall(endBarCount: 4, endBarDiaMm: 16), _cfg);
    expect(short.seismicConcentratedCheck, startsWith('FAIL'));
    expect(short.seismicConcentratedCheck, contains('804'));
  });

  test('two 16 mm bars at each end fail, and the shortfall is printed', () {
    final w = designWall(_wall(endBarCount: 2, endBarDiaMm: 16), _cfg);
    expect(w.seismicConcentratedCheck, startsWith('FAIL'));
    expect(w.seismicConcentratedCheck, contains('402'));
  });

  test('a 10 mm end bar fails the 12 mm floor even with the area', () {
    final w = designWall(_wall(endBarCount: 21, endBarDiaMm: 10), _cfg);
    expect(w.seismicConcentratedCheck, startsWith('FAIL'));
    expect(w.seismicConcentratedCheck, contains('10 mm against 12 mm'));
  });
  // The schedule is where the steel is cut from, so the rows and the engine's
  // own answer are the same answer. A wall whose tie is a sentence on the wall
  // sheet and no row on the schedule is a tie nobody bends.
  test('the schedule carries the tie and the end bars as steel', () {
    final w = designWall(_wall(rho: 1.2, endBarCount: 8, endBarDiaMm: 16), _cfg);
    final rows = wallElementSchedule(w, fcu: 30, fy: 400).rows;
    final t = rows.firstWhere((r) => r.mark.endsWith('-T'));
    expect(t.diameterMm, w.tieDiaMm);
    expect(t.spacingMm, w.tieSpacingMm);
    expect(t.count, greaterThan(0));
    final e = rows.firstWhere((r) => r.mark.endsWith('-E'));
    expect(e.diameterMm, 16);
    expect(e.count, 16, reason: 'eight at each of the two ends');
  });

  test('a wall with no ties carries no tie row, and says nothing false', () {
    final w = designWall(_wall(rho: 0.25), _cfg);
    final rows = wallElementSchedule(w, fcu: 30, fy: 400).rows;
    expect(w.tieDiaMm, isNull);
    expect(rows.where((r) => r.mark.endsWith('-T')), isEmpty);
  });

  test('the end row is the computed bundle: 12 mm, fifteen a side', () {
    final w = designWall(_wall(), _cfg);
    final e = wallElementSchedule(w, fcu: 30, fy: 400).rows
        .firstWhere((r) => r.mark.endsWith('-E'));
    expect(e.diameterMm, 12);
    expect(e.count, 30, reason: 'fifteen at each of the two ends');
  });
  // 6-8-3-5 / Eq 6-65, printed p.6-92: the shear. A wall whose steel was sized
  // on bending and a minimum has not been checked against its shear, and the
  // row has to say which of the two states it is in.
  test('no shear entered is said out loud, not left to the reader', () {
    final w = designWall(_wall(), _cfg);
    expect(w.shear65Check, startsWith('NO SHEAR ENTERED'));
    expect(w.shear65Check, contains('6-8-3-5'));
    expect(w.shear65Check, contains('p.6-92'));
    expect(w.shear65Check, contains('not designed for shear'));
    expect(w.shearDemandMpa, isNull);
  });

  test('a wall inside Eq 6-65 passes with its two numbers', () {
    final w = designWall(_wall(qU: 300), _cfg);
    expect(w.shear65Check, startsWith('OK'));
    expect(w.shear65Check, contains('1.25'));
    expect(w.shear65Check, contains('dropped'));
    expect(w.shearDemandMpa, lessThan(w.shearCapacityMpa!));
  });

  test('a wall over Eq 6-65 fails, and the numbers are printed', () {
    final w = designWall(_wall(qU: 900), _cfg);
    expect(w.shear65Check, startsWith('FAIL'));
    expect(w.shearDemandMpa, greaterThan(w.shearCapacityMpa!));
  });
  // The engine is not what the engineer holds; the plate is. A row that stops at
  // the engine is a row nobody reads.
  test('the plate carries the shear state in the engine\'s own words', () {
    const input = WallPlateInput(
      mark: 'W1',
      lengthMm: 4000,
      heightMm: 3000,
      thicknessMm: 200,
      coverMm: 25,
      meshes: <WallMesh>[],
      shearNote: 'NO SHEAR ENTERED: this wall is not designed for shear.',
    );
    final notes = WallPlate(input: input).views().expand((v) => v.notes).join('\n');
    expect(notes, contains('NO SHEAR ENTERED'));
  });
  // The app's own path: the model's walls, designed. A wall with no Q_u must
  // come out saying so, and a wall with one must come out with a verdict - the
  // two are different walls and the page must not read them the same.
  test('a wall with no Q_u and a wall with one are not the same wall', () {
    const inputs = WallInputsOfProject(
      fcu: 35,
      fy: 400,
      fcd: 15,
      dc: 16,
      dcs: 8,
      ka: 0.8,
      cbd: 0.85,
      coverMm: 25,
      verticalBarMm: 12,
      verticalSpacingMm: 200,
      horizontalBarMm: 12,
      horizontalSpacingMm: 200,
      rhoPct: 0.25,
      exposureSection: null,
    );
    const walls = <WallNode>[
      WallNode(
        id: 'W1',
        x0: 0,
        y0: 0,
        x1: 4,
        y1: 0,
        thicknessM: 0.2,
        heightM: 3,
      ),
      WallNode(
        id: 'W2',
        x0: 0,
        y0: 4,
        x1: 4,
        y1: 4,
        thicknessM: 0.2,
        heightM: 3,
        qUKn: 300,
        seismicWall: true,
      ),
    ];
    final designs = wallDesignsForModel(walls: walls, inputs: inputs);
    expect(designs, hasLength(2));
    expect(designs[0].shear65Check, startsWith('NO SHEAR ENTERED'));
    expect(designs[1].shear65Check, startsWith('OK'));
  });

  test('a wall another wall dies into reports the intersection on its length', () {
    // cl 6-8-3-3-3 (أ) sends concentrated steel to the intersections, and the
    // wall that RECEIVES a tee has no joint at either of its own ends. Fed from
    // the ends alone the row said "no intersection" about the commonest
    // intersection in a plan.
    final w = designWall(
      _wall(spanJoints: const <WallEndJoint>[
        WallEndJoint(kind: 'tee', otherIds: <String>['W2'], alongM: 2.0),
      ]),
      _cfg,
    );
    final c = w.checks.firstWhere((Check c) => c.id == 'seismic_intersections');
    expect(c.verdict, CheckVerdict.review);
    expect(c.noteEn, contains('tee with W2 at 2.00 m along its length'));
    expect(c.noteEn, contains('UNDETERMINED'));
  });

  test('a wall with nothing on its length and nothing at its ends says so', () {
    final w = designWall(_wall(), _cfg);
    final c = w.checks.firstWhere((Check c) => c.id == 'seismic_intersections');
    expect(c.verdict, CheckVerdict.notApplicable);
  });

  test('6-5-2-2-2 (p.6-62): 15 d_b of the vertical bar caps the horizontal '
      'spacing, and 200 mm alone is looser than the page', () {
    // A 10 mm vertical bar allows 150 mm, so a 200 mm horizontal spacing is
    // outside the clause - and it is the row, not the reader, that says so.
    final w = designWall(_wall(barDiaMm: 10, hBarSpacingMm: 200), _cfg);
    final c = w.checks.firstWhere((Check c) => c.id == 'horizontal_bar_spacing');
    expect(c.limit, 150);
    expect(c.verdict, CheckVerdict.fail);

    // A 16 mm vertical bar reaches the 200 cap, so 200 passes.
    final wide = designWall(_wall(barDiaMm: 16, hBarSpacingMm: 200), _cfg);
    final cw = wide.checks.firstWhere(
      (Check c) => c.id == 'horizontal_bar_spacing',
    );
    expect(cw.limit, 200);
    expect(cw.verdict, CheckVerdict.pass);
  });

  test('a seismic wall takes the smaller of 15 d_b and 6-8-3-3-2 (b)\'s 200',
      () {
    // 6-8-3-3-2-ب prints 200 mm, and 6-8-3-1-ب lets 6-5 be used only within
    // 6-8's limits: on a 10 mm vertical bar the ceiling is 150, not 200.
    final w = designWall(_wall(barDiaMm: 10, hBarSpacingMm: 200), _cfg);
    final c = w.checks.firstWhere((Check c) => c.id == 'horizontal_bar_spacing');
    expect(c.limit, 150);
  });

  test('a joint where a wall ends carries (ج)\'s steel, and a crossing does not', () {
    // The reference plan's tee: W2's own end dies into W1's length at 3.00 m.
    // 6-8-3-3-3 (أ) puts concentrated steel at the intersection and (ج) is the
    // only amount in the clause, at every end of a wall - so the joint is
    // quantified by W2's section, 200 x 4000 = 800,000 mm2.
    final tee = designWall(
      _wall(spanJoints: const <WallEndJoint>[
        WallEndJoint(
          kind: 'tee',
          otherIds: <String>['W2'],
          alongM: 3.0,
          endingAcMm2: 800000,
        ),
      ]),
      _cfg,
    );
    final String note = _row(tee, 'seismic_intersections').noteEn;
    expect(note, contains('1600 mm2 inside the critical region'));
    expect(note, contains('800 mm2 outside it'));
    expect(note, contains('critical region'));
    expect(note, isNot(contains('UNDETERMINED')));

    // A crossing: no wall ends at it, so (ج) has no end to attach to and
    // figure 6-43 prints no amount. The row says so and prints no ratio.
    final cross = designWall(
      _wall(spanJoints: const <WallEndJoint>[
        WallEndJoint(kind: 'cross', otherIds: <String>['W3'], alongM: 2.0),
      ]),
      _cfg,
    );
    final String crossNote = _row(cross, 'seismic_intersections').noteEn;
    expect(crossNote, contains('UNDETERMINED'));
    expect(crossNote, isNot(contains('0.2 per cent of its section')));
  });
}
