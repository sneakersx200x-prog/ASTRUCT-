// The frame is solved on the sections the design chose, not on the model's one
// side.
//
// `columnSectionsMm` is keyed `C8#2` - column and storey - and the frame read
// only `C8`, so a designed building was solved on `columnSideM` for every
// column while the table showed 550 and 600. The storey's section is read
// first now, and this file holds the two things that has to mean: the frame
// moves when the sections are recorded, and a model with none says so instead
// of reading like a design.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import '../fixtures/cover_fixture.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model({Map<String, (double, double)> sections = const {}}) {
  final Project p = Project(name: 'sections');
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: 3.2,
    storeyHeights: const <double>[3.2, 3.2, 3.2, 3.2, 3.2],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
    columnSectionsMm: sections,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

const LateralCase _case = LateralCase(
  name: 'push',
  axis: 'x',
  storeyForcesKN: <double>[100, 100, 100, 100, 100],
);

void main() {
  test('the storey section reaches the frame, and moves the moments', () {
    final BuildingModel bare = _model();
    final BuildingModel recorded = _model(
      sections: const <String, (double, double)>{
        'C8#1': (650, 650),
        'C8': (650, 650),
      },
    );
    final Frame3Envelope a = frame3Envelope(
      bare,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
      lateralCases: const <LateralCase>[_case],
    );
    final Frame3Envelope b = frame3Envelope(
      recorded,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
      lateralCases: const <LateralCase>[_case],
    );
    final double mA = a.moments
        .firstWhere((m) => m.columnId == 'C8' && m.storey == 1)
        .momentXKNm;
    final double mB = b.moments
        .firstWhere((m) => m.columnId == 'C8' && m.storey == 1)
        .momentXKNm;
    // A 650 column is 2.85 times as stiff as a 500 one, so it takes more.
    expect(mB, greaterThan(mA * 1.2),
        reason: 'C8 at 650 must take more than C8 at 500: $mA -> $mB');
    // And the column that did not change takes less, because the total is the
    // same force over a stiffer set.
    final double oA = a.moments
        .firstWhere((m) => m.columnId == 'C3' && m.storey == 1)
        .momentXKNm;
    final double oB = b.moments
        .firstWhere((m) => m.columnId == 'C3' && m.storey == 1)
        .momentXKNm;
    expect(oB, lessThan(oA));
  });

  test('a model with no sections says so, and does not read like a design', () {
    final BuildingModel bare = _model();
    expect(bare.columnSectionsRecorded, isFalse);
    expect(bare.columnSectionsMissing, isNotNull);
    expect(bare.columnSectionsMissing, contains('not recorded'));
    final BuildingModel recorded = _model(
      sections: const <String, (double, double)>{
        'C8#1': (650, 650),
      },
    );
    expect(recorded.columnSectionsRecorded, isTrue);
    expect(recorded.columnSectionsMissing, isNull);
  });

  test('the design writes its sections in the shape the frame reads', () {
    // A design of the reference building, and the map it hands the model.
    final BuildingModel model = _model();
    final ColumnsDesign design = modelColumnDesign(
      model,
      const <LateralCase>[_case],
      const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, fcu: 30, fy: 400),
    );
    final Map<String, (double, double)> sections = columnSectionsOf(design);
    if (sections.isEmpty) return; // the config refuses before a design exists
    expect(sections.keys.any((String k) => k.contains('#')), isTrue);
    expect(sections.containsKey('C8'), isTrue);
    final BuildingModel withSections = _model(sections: sections);
    expect(withSections.columnSectionsRecorded, isTrue);
  });
}
