// No exposure section, no cover - for the slab and the wall too.
//
// designCover returned the typed number when the project stated no section, so
// a member was designed at a cover the table allows for section 1 at f_cu > 25
// and for nothing else. The readers now say they have no cover instead of
// handing one over, and the callers that own their own refusal text are the two
// that are still being changed by their own agents (beam, pile cap).
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/covers/cover_table.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

Project _project({String? section}) => Project(
  name: 'P',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{
      'slab': 25.0,
      if (section != null) 'crackSection': section,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'barDia': 12.0},
    'walls': <String, dynamic>{'verticalBarMm': 12.0},
  },
);

void main() {
  test('the slab has no cover when the project states no section', () {
    expect(slabCoverMm(ProjectInputs(project: _project())), isNull);
    // And a cover when it does: Table 4-13, walls and solid slabs, f_cu 30,
    // section 3 is 25 mm and section 4 is 35 mm.
    expect(
      slabCoverMm(ProjectInputs(project: _project(section: 'third'))),
      closeTo(25, 1e-9),
    );
    expect(
      slabCoverMm(ProjectInputs(project: _project(section: 'fourth'))),
      closeTo(35, 1e-9),
    );
  });

  test('the wall has no cover when the project states no section', () {
    expect(wallsInputsOf(_project(), null).coverMm, isNull);
    expect(
      wallsInputsOf(_project(section: 'fourth'), null).coverMm,
      closeTo(35, 1e-9),
    );
  });

  test('the nullable read is the one that refuses, and the old one is named',
      () {
    // The two are not the same function with two names: one answers null, the
    // other still answers a number, and the difference is the defect.
    expect(
      designCoverOrNull(
        typedMm: 25,
        section: null,
        column: CoverColumn.general,
        fcu: 30,
        largestBarMm: 16,
      ),
      isNull,
    );
    expect(
      designCover(
        typedMm: 25,
        section: null,
        column: CoverColumn.general,
        fcu: 30,
        largestBarMm: 16,
      ).mm,
      25,
    );
    expect(
      designCoverOrNull(
        typedMm: 25,
        section: ExposureSection.fourth,
        column: CoverColumn.general,
        fcu: 30,
        largestBarMm: 16,
      )!.mm,
      40,
    );
  });
}
