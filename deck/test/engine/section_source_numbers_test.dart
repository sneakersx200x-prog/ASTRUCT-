// What the section mode checks against, before and after.
//
// Before: the workbook's frozen cells (another building's reactions).
// After: the project's own frame.
//
// Two sections, the same project, the same config. The numbers printed here are
// the reason the fix moves sizes, and they are printed rather than asserted:
// this test records the difference, it does not bless either side.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import '../fixtures/cover_fixture.dart';

const ColumnsConfig _config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
  fcu: 30,
  fy: 400,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

/// His 15 x 12 m plan: three 5 m bays by two 6 m bays, five floors - the same
/// building `beam_supports_test` solves.
BuildingModel _model() {
  final Project project = Project(name: 'section source');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(project: project, beamWidthMm: 250, columnLeastDimensionMm: 500),
  );
}

(int, int, int, int) _counts(SectionCheck s) {
  var rows = 0, notComputed = 0, pass = 0, fail = 0;
  for (final ColumnGroupResult g in s.groups) {
    if (!g.active) continue;
    for (final ColumnCheck r in columnChecks(
      g,
      // Not null here: this fixture states the bracing, and a design with
      // no stated bracing carries no groups at all - so a group in hand is
      // a group whose cap was read.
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
  test('two sections, the workbook and the project', () {
    final BuildingModel model = _model();
    for (final double side in <double>[450, 300]) {
      final SectionCheck before = checkSection(
        bMm: side,
        hMm: side,
        config: _config,
        designWith: (Map<String, double> ov) =>
            workbookReferenceDesign(_config, ov),
      );
      final SectionCheck after = checkSection(
        bMm: side,
        hMm: side,
        config: _config,
        designWith: (Map<String, double> ov) =>
            modelColumnDesign(model, const [], _config, ov),
      );
      final (int rb, int nb, int pb, int fb) = _counts(before);
      final (int ra, int na, int pa, int fa) = _counts(after);
      final double? axialBefore = before.groups.isEmpty
          ? null
          : before.groups.first.reactionKN;
      final double? axialAfter = after.groups.isEmpty
          ? null
          : after.groups.first.reactionKN;
      // The section is checked against a different building now: the axial is
      // the project's, and it is not the workbook's frozen 190.0.
      expect(axialAfter, isNotNull);
      expect((axialAfter! - axialBefore!).abs(), greaterThan(0.5),
          reason: 'the project\'s axial has to differ from the sheet cell, or '
              'the section is still being checked against the workbook');
      // ignore: avoid_print
      print('${side.toInt()} x ${side.toInt()}: '
          'workbook rows $rb (pass $pb, fail $fb, notComputed $nb), '
          'axial ${axialBefore?.toStringAsFixed(1)} kN  |  '
          'project rows $ra (pass $pa, fail $fa, notComputed $na), '
          'axial ${axialAfter?.toStringAsFixed(1)} kN');
    }
  });
}
