// One reading designs the columns once, and the footings stand on that design.
//
// The guard is a count, not a stopwatch: a reading used to run the whole column
// design three times on the heavy project - the cover loop's passes, then the
// footing set designing the columns again from the same model and the same
// cases - and a timing test passes on a fast machine whatever the code does.
//
// The footing sizes are pinned beside the count because the count alone would
// stay green through a design that changed under it: passing the settled design
// in was a correction, and a correction that moves a number is a number that has
// to be seen, not smoothed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart' show referenceBuilding;

/// Twelve storeys on 300 mm columns with a 50 mm cover: the bar settles at
/// 20 mm, so the cover loop runs twice. On the reference building it settles at
/// the default 16 and runs once - which is why that building could not show the
/// defect the count is here to catch.
Project _heavy() => referenceProject(name: 'heavy')
  ..setValue('model', 'floors', 12)
  ..setValue('model', 'storeyHeights',
      <double>[3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0])
  ..setValue('model', 'columnSideM', 0.30)
  ..setValue('loads', 'live', 9.0)
  ..setValue('loads', 'extra', 4.0)
  ..setValue('cover', 'column', 50);

List<String> _sizes(ProjectReading r) => <String>[
      for (final FootingResult f in r.footings?.results ?? const <FootingResult>[])
        '${f.code} ${f.sizeBM.toStringAsFixed(2)}x${f.sizeLM.toStringAsFixed(2)}',
    ];

void main() {
  test('the reference reading designs the columns once', () {
    final Project p = referenceProject(name: 'reference');
    final BuildingModel m = referenceBuilding(p);
    columnDesignRuns = 0;
    footingDesignRuns = 0;
    final ProjectReading r = ProjectReading.read(project: p, model: m);

    expect(columnDesignRuns, 1,
        reason: 'the cover loop ran once and the footing set designed nothing '
            'of its own');
    expect(footingDesignRuns, 1);
    expect(r.columns?.largestBarDiaMm, 16.0);
    expect(_sizes(r).take(5), <String>[
      'C1-G1 2.05x2.05',
      'C2-G1 2.60x2.60',
      'C3-G1 1.95x1.95',
      'C4-G1 2.40x2.45',
      'C5-G1 3.00x3.00',
    ]);
  });

  test('a bar that outgrows its cover costs one more pass, not a second design',
      () {
    final Project p = _heavy();
    final BuildingModel m = referenceBuilding(p);
    columnDesignRuns = 0;
    footingDesignRuns = 0;
    final ProjectReading r = ProjectReading.read(project: p, model: m);

    expect(columnDesignRuns, 2,
        reason: 'the cover loop ran twice - the bar settled above the default - '
            'and the footing set added none');
    expect(r.columns?.largestBarDiaMm, 20.0);
    expect(r.columns?.config.coverBarMm, 20.0,
        reason: 'the footings stand on the design at the cover its bar asks for');
    expect(_sizes(r).take(3), <String>[
      'C1-G1 3.55x3.55',
      'C2-G1 5.15x5.15',
      'C3-G1 3.55x3.55',
    ]);
  });
}
