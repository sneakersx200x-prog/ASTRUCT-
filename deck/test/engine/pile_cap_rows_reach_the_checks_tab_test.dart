// A pile cap's rows reach the checks tab.
//
// `checkOfCapRow` was written and never called, and `ProjectReading` carried no
// caps at all: the strut row and the two node rows were designed, named and -
// once they were cited - still never reached the list the checks tab prints.
// A row with a clause and a page that nobody can see is worth nothing.
//
// This file holds the wiring: a project with a pile cap in it produces cap rows
// on the shared checks list, with their ids and their clause.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';

void main() {
  test('the cap rows are on the list, with their ids', () {
    final Project p = referenceProject();
    p.setValue('pileCap', 'pileCount', 4);
    p.setValue('pileCap', 'aggregate', 20.0);
    final BuildingModel m = modelFor3D(p)!;
    final ProjectReading r = ProjectReading.read(project: p, model: m);
    expect(r.pileCaps, isNotNull, reason: 'the reading carries no caps');
    final List<ElementCheck> checks = checksForModel(r);
    final List<ElementCheck> capRows = <ElementCheck>[
      for (final ElementCheck c in checks)
        if (c.elementId.startsWith('cap-')) c,
    ];
    expect(capRows, isNotEmpty,
        reason: 'the cap designed no rows, or none reached the list');
    final Set<String> ids = <String>{for (final ElementCheck c in capRows) c.check.id};
    expect(ids, contains('cap.strut'));
    // The row says where its number comes from: a clause with its page, or the
    // app's own decision stated as one.
    for (final ElementCheck c in capRows) {
      expect(c.check.id, isNotEmpty);
      expect(c.check.source, isNotNull);
    }
    // And no row is dropped for want of a citation: every check the cap
    // designed is on the list. A row that is skipped is a silent refusal.
    final int designed = <CapCheck>[
      for (final PileCapAtColumn c in r.pileCaps!.caps)
        ...?c.result?.checks,
    ].length;
    expect(capRows.length, designed,
        reason: 'the cap designed $designed rows and $capRows reached the list');
  });
}
