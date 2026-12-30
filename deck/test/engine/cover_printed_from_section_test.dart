// The cover the design uses is the table's, not the fixture's 25.
//
// The old tests pin 25 (test/fixtures/cover_fixture.dart) so they measure the
// steel and not the cover. This one measures the cover: a project in section 4
// with a two-hour fire, and the two design paths that used to take a default.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

BuildingModel _model(Project project) => BuildingModel.forTests(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 3,
  inputs: ProjectInputs(
    project: project,
    beamWidthMm: 250,
    columnLeastDimensionMm: 500,
  ),
);

/// The reference building in the fourth section, rated for two hours, with the
/// covers the engineer typed: 25 for the column and the beam.
Project _project({required ExposureSection section, required num hours}) {
  final Project p = Project(name: 'reference');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('cover', kCrackSectionKey, section.name);
  p.setValue('cover', 'fireHours', hours);
  p.setValue('cover', 'column', 25);
  p.setValue('cover', 'beam', 25);
  p.setValue('cover', 'slab', 25);
  p.setValue('footings', 'cover', 50);
  p.setValue('cover', 'aggregate', 'carbonate');
  p.setValue('cover', 'beamSupport', 'continuous');
  p.setValue('cover', 'prestressed', 'no');
  return p;
}

void main() {
  test('section 4 at two hours: the column is designed at 40 mm, not 25', () {
    final Project p = _project(section: ExposureSection.fourth, hours: 2);
    final BuildingModel m = _model(p);
    final double cover =
        columnsConfigOf(model: m, project: p, fcu: 30, fy: 400).coverMm;
    // جدول (٤-١٣) for the fourth section at f_cu 30 asks 40, and بند ٢-٢٨ at two
    // hours asks 40 for the column: the two agree, and neither is the 25 typed.
    expect(cover, 40);
  });

  test('section 4 at two hours: the beam is designed at 40 mm, not 25', () {
    final Project p = _project(section: ExposureSection.fourth, hours: 2);
    final BuildingModel m = _model(p);
    final BeamLineDesign? d = designBeamLineWithLoads(
      m,
      m.beamLines.first,
      fcu: 30,
      fy: 400,
    );
    expect(d, isNotNull);
    // The fire row at two hours asks 30 for a 250 mm continuous beam and the
    // table asks 40 for the section, so 40 governs.
    expect(d!.inputs.coverMm, 40);
  });

  test('the first section at two hours: the fire clause governs the column', () {
    final Project p = _project(section: ExposureSection.first, hours: 2);
    final BuildingModel m = _model(p);
    final double cover =
        columnsConfigOf(model: m, project: p, fcu: 30, fy: 400).coverMm;
    // Section 1 asks 20 at f_cu 30 and the fire row asks 40: the fire governs,
    // and 25 typed would have been five millimetres under it.
    expect(cover, 40);
  });
}
