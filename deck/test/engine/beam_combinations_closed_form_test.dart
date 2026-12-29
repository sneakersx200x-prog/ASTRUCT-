// The line designed on the clause's combinations, against the line designed on
// one number.
//
// The app designs on 1.40 D + 1.60 L - equation (3-1) - and on nothing else, so
// a building whose live load is heavy enough for (3-2), 1.50 (D + L), is
// designed lighter than the clause asks. This test runs both paths on the same
// building and prints the difference line by line: the steel before, the steel
// after, the change and the equation that governed.
//
// The assertion is one-sided on purpose: the envelope may only add. Every
// equation that runs has a dead factor of at least 1.40 or a (D + L) sum that
// is at least (3-1) where it applies, so a line that came out lighter would be
// an envelope that lost a case.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

/// His 15 x 12 m plan: three 5 m bays by two 6 m bays, five floors, the
/// reference loads. The same building the beam tests use.
BuildingModel _model() {
  final Project project = Project(name: 'combinations');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  project.setValue('cover', 'slab', 20);
  return BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('every line is designed on its combinations, and says which', () {
    final BuildingModel m = _model();
    final List<String> rows = <String>[
      'line | steel before mm2 | steel after mm2 | change | equation',
    ];
    var changed = 0;
    var same = 0;
    var lighter = 0;
    var worstPct = 0.0;
    String worstLine = '';
    var totalBefore = 0.0;
    var totalAfter = 0.0;

    for (final BeamLine line in m.beamLines) {
      final BeamLineDesign? before = designBeamLineWithLoads(m, line);
      final BeamLineCombinations? after = designBeamLineOnCombinations(m, line);
      if (before == null || after == null) continue;
      final double b = before.design.asPosMm2 + before.design.asNegMm2;
      final double a =
          after.governing.design.asPosMm2 + after.governing.design.asNegMm2;
      final double pct = b <= 0 ? 0 : (a - b) / b * 100;
      totalBefore += b;
      totalAfter += a;
      if (pct.abs() < 1e-9) {
        same++;
      } else if (pct > 0) {
        changed++;
      } else {
        lighter++;
      }
      if (pct > worstPct) {
        worstPct = pct;
        worstLine = line.name;
      }
      rows.add(
        '${line.name} | ${b.toStringAsFixed(0)} | ${a.toStringAsFixed(0)} | '
        '${pct.toStringAsFixed(1)}% | ${after.governing.combinationId}',
      );
    }
    for (final String r in rows) {
      print(r);
    }
    print('TOTAL ${totalBefore.toStringAsFixed(0)} -> '
        '${totalAfter.toStringAsFixed(0)} mm2');

    expect(rows.length, greaterThan(1));
    // The number, by hand, not path against path. The reference loads are dead
    // 6.895 (slab 0.140 x 25 = 3.500, plus finishes 1.995, plaster 0.400 and
    // partitions 1.000) and live 2.000. Live is 29 % of dead, so (3-2) applies:
    // 1.50 x (6.895 + 2.000) = 13.3425, against (3-1)'s 1.40 x 6.895 + 1.60 x
    // 2.000 = 12.853. The larger governs, and this is the assertion that fails
    // if the design ever goes back to (3-1) alone. ECP 2025, 3-2-1-1, p.3-2.
    expect(m.loads.gravityCombinations!.governing.id, '3-2');
    expect(m.loads.gravityCombinations!.governing.knm2, closeTo(13.3425, 1e-9));
    expect(m.designLoadKnm2, closeTo(13.3425, 1e-9),
        reason: 'the design load is the governing equation, not 12.853');
    // The envelope may only add: see the note at the top of the file.
    expect(lighter, 0, reason: 'a line came out lighter than (3-1)');
    expect(totalAfter, greaterThanOrEqualTo(totalBefore - 1e-9));
    // Every line is unchanged, and that is the result now: the design load is
    // the governing gravity combination itself, so the "before" path in this
    // file - the app designing on (3-1) alone - no longer exists. The envelope
    // can only add, and it adds nothing because the design already took it.
    // The number that used to be asserted here (changed > 0) was the defect
    // this file was written to show.
    expect(changed, 0,
        reason: 'no line changed: the combinations did not run, or (3-2) was '
            'gated out on a building where it applies');
    print('changed=$changed same=$same worst=$worstLine ${worstPct.toStringAsFixed(1)}%');
  });

  test('the three governing designs each carry their own equation', () {
    final BuildingModel m = _model();
    final BeamLine line = m.beamLines.first;
    final BeamLineCombinations? c = designBeamLineOnCombinations(m, line);
    expect(c, isNotNull);
    expect(c!.governing.combinationId, isNotNull);
    expect(c.hogging.combinationId, isNotNull);
    expect(c.shear.combinationId, isNotNull);
    // What was tried is recorded, so the report can print the equations that
    // did not govern as well as the one that did.
    expect(c.run, isNotEmpty);
    for (final String r in c.run) {
      expect(r, contains('kN/m2'));
    }
  });

  test('a building with no live load gets no combination design', () {
    final Project project = Project(name: 'no live');
    project.setValue('slab', 'fcu', 30);
    project.setValue('slab', 'fy', 400);
    final BuildingModel m = BuildingModel(
      xSpans: const <double>[5],
      ySpans: const <double>[6],
      floors: 2,
      // No loads at all: a model built with nothing given falls back to the
      // sheet's reference building, which is the seam this file is about, so
      // the empty model has to say so.
      loads: LoadModel.none(slabThicknessM: 0.14),
      inputs: ProjectInputs(
        project: project,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    expect(designBeamLineOnCombinations(m, m.beamLines.first), isNull);
  });
}
