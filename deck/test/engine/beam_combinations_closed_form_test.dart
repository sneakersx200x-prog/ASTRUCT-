// The line designed on the clause's combinations, against the line designed on
// one number.
//
// The app designs on 1.40 D + 1.60 L - equation (3-1) - and on nothing else, so
// a building whose live load is heavy enough for (3-2), 1.50 (D + L), is
// designed lighter than the clause asks. This test runs both paths on the same
// building and prints the difference line by line: the steel before, the steel
// after, the change and the equation that governed.
//
// The assertion is one-sided on purpose: the envelope may only add demand.
// Every equation that runs has a dead factor of at least 1.40 or a (D + L) sum
// that is at least (3-1) where it applies, so a line that came out lighter at
// the same section would be an envelope that lost a case.
//
// Steel is compared at equal depth only. A case that pushes the section one
// 50 mm step deeper carries less steel in a deeper beam, which is the section
// answering the moment and not the envelope losing one - with the cover at the
// fire clause's 30 mm instead of the typed 25, four lines sit on that boundary
// (600 -> 650) and their steel falls 5 to 8 per cent while their demand rises.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

/// His 15 x 12 m plan: three 5 m bays by two 6 m bays, five floors, the
/// reference loads. The same building the beam tests use.
BuildingModel _model() {
  final Project project = Project(name: 'combinations');
  project.put(StorageKey.slabFcu, 30);
  project.put(StorageKey.slabFy, 400);
  project.put(StorageKey.coverSlab, 20);
  return BuildingModel.forTests(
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
    var deeperLines = 0;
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
      final bool deeper =
          after.governing.design.depthMm > before.design.depthMm + 1e-9;
      if (deeper) deeperLines++;
      if (pct.abs() < 1e-9) {
        same++;
      } else if (pct > 0) {
        changed++;
      } else if (!deeper) {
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
    // The envelope may only add at the same section: see the note at the top of
    // the file. A deeper section carries less steel and is counted separately.
    expect(
      lighter,
      0,
      reason: 'a line came out lighter than (3-1) at the same depth',
    );
    // And it must actually run: a test where every line is unchanged would
    // pass every expectation above while proving nothing.
    expect(changed, greaterThan(0),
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
    project.put(StorageKey.slabFcu, 30);
    project.put(StorageKey.slabFy, 400);
    final BuildingModel m = BuildingModel.forTests(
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
