// Every row on the checks tab has an id.
//
// Twelve footings printed three rows each with no check id: "Bearing under the
// loaded area", "Sliding at the footing, 8-8-2-4" and "Overturning at the
// footing, 8-8-2-4". A row with no id is a row neither the reader nor this app
// can name - and on the reference building that was 36 of them, 24 of which
// said "not computed".
//
// The ids are the footing's own three checks: bearing, sliding, overturning.
// This file holds them: a builder that constructs a Check without an id fails
// here rather than on a page.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';

void main() {
  test('no row on the reference building is anonymous', () {
    final Project p = referenceProject();
    final BuildingModel m = modelFor3D(p)!;
    final ProjectReading r = ProjectReading.read(project: p, model: m);
    final List<ElementCheck> checks = checksForModel(r);
    final List<String> anonymous = <String>[
      for (final ElementCheck c in checks)
        if (c.check.id.isEmpty) '${c.elementName}: ${c.check.nameKey}',
    ];
    expect(anonymous, isEmpty,
        reason: 'these rows carry no id: ${anonymous.take(6).join(" | ")}');
  });

  test('the footing rows carry the three ids', () {
    final Project p = referenceProject();
    final BuildingModel m = modelFor3D(p)!;
    final ProjectReading r = ProjectReading.read(project: p, model: m);
    final Set<String> ids = <String>{
      for (final ElementCheck c in checksForModel(r)) c.check.id,
    };
    expect(ids, containsAll(<String>['bearing', 'sliding', 'overturning']));
  });
}
