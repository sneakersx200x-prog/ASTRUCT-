import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/tools/crack_width.dart'
    show ExposureSection;

// A footing set that comes back empty says why. It used to say "the column has
// no design rows: its design was refused or never ran" for every column - a
// sentence that names nothing, printed while the brace state that caused it sat
// in the config the same function had just built.
void main() {
  const FootingsConfig config = FootingsConfig(
    qAllow: 250,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.4,
    soilDensity: 18,
    concreteDensity: 25,
  );

  BuildingModel model({bool brace = false}) {
    final project = Project(name: 'footing refusal');
    project.setValue('slab', 'fcu', 30);
    project.setValue('slab', 'fy', 400);
  // The cover, which the column design refuses without: `columnsConfigOf` builds
  // `coverMm = 0` when the project has not written `cover/column`, and the
  // refusal comes before the loads. With nobody stating it every column is
  // refused, the footing set comes back empty, and the test reads the empty set
  // as an answer.
  project.setValue('cover', 'column', 25);
  project.setValue('cover', 'beam', 25);
  project.setValue('cover', 'crackSection', 'second');
    // The exposure section is a required input now: the cover is read through
    // Table 4-13 and the design refuses without it. This is a fixture that
    // describes a project, so it states one - the design refusing on a project
    // that never answered is the design working, not this test.
    project.setValue('cover', kCrackSectionKey, ExposureSection.first.name);
    if (brace) {
      project.setValue('model', 'columnBraceX', 1);
      project.setValue('model', 'columnBraceY', 1);
      project.setValue('model', 'braceConditions', true);
    }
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

  FootingsDesign design(BuildingModel m) => footingsForModel(
    m,
    lateralCases: const [],
    config: config,
    columnsConfig: columnsConfigOf(
    model: m,
    project: m.inputs?.project,
    fcu: config.fcu,
    fy: config.fy,
    lateralCases: const <LateralCase>[],
    seismicProject: false,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  ),
  );

  test('an unstated brace is named in the reason, not swallowed', () {
    final FootingsDesign d = design(model());
    expect(d.results, isEmpty);
    expect(d.skipped, hasLength(12));
    for (final FootingSkipped s in d.skipped) {
      expect(s.reasons, hasLength(1), reason: s.column);
      expect(s.reasons.single.key, kBraceNoteUnstatedBoth, reason: s.column);
      expect(s.reasons.single.args, <String>['X', 'Y'], reason: s.column);
    }
  });

  test('the same model with the brace stated designs twelve footings', () {
    final FootingsDesign d = design(model(brace: true));
    expect(d.results, hasLength(12));
    expect(d.skipped, isEmpty);
  });
}
