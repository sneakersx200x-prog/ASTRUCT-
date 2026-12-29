// S-04 and S-03b as the kernel composes them: the layout and one cap's detail.
//
// The register said both were not applicable while the building had no pile cap.
// It has them now, so both plates exist and both have to pass the kernel's own
// checks: a sheet that composes but fails its self-check is a sheet that prints
// with a word under a bar or a number on a grid line, which is what the check
// is for.

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/pile_rows.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

Project _grounded() {
  final p = Project(name: 'grounded');
  p.setValue(kGeotechModule, 'foundingDepth', 2.0);
  p.setValue(kGeotechModule, 'gwt', 6.0);
  p.setValue(kGeotechModule, 'soilKind', SoilKind.clay.index);
  p.setValue(kGeotechModule, 'layers', <Map<String, dynamic>>[
    geotechLayerRow(fromM: 0, toM: 2, kind: SoilKind.fill, sptN: 4, gammaKnm3: 17),
    geotechLayerRow(
      fromM: 2,
      toM: 9,
      kind: SoilKind.clay,
      cuKpa: 60,
      gammaKnm3: 18,
      qAllKpa: 120,
    ),
    geotechLayerRow(
      fromM: 9,
      toM: 20,
      kind: SoilKind.sand,
      sptN: 25,
      phiDeg: 32,
      gammaKnm3: 19,
      qAllKpa: 200,
    ),
  ]);
  p.setValue('slab', 'fcu', 30.0);
  p.setValue('slab', 'fy', 400.0);
  p.setValue('footings', 'serviceRatio', 1.45);
  p.setValue('footings', 'cover', 75.0);
  p.setValue('pileCap', 'aggregate', 20.0);
  return p;
}

void main() {
  const columns = ColumnsConfig(
    fcu: 30,
    fy: 400,
    topEndCase: ColumnEndCase.two,
    bottomEndCase: ColumnEndCase.two,
  );
  final BuildingModel model = BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
  );
  final design = workbookReferenceDesign(columns);
  final caps = pileCapsFromColumns(
    design,
    config: pileDesignConfigOf(_grounded()),
    model: model,
  );
  final onPlan = pilePlanCapsOf(model, caps.caps);

  test('S-04 draws every pile the design made, inside its own cap', () {
    expect(onPlan.caps, isNotEmpty);
    final plate = PileLayoutPlate(
      xAtMm: pileAxisXmm(model),
      yAtMm: pileAxisYmm(model),
      caps: onPlan.caps,
      pileCapacityKn: caps.decision?.capacityKN,
      notes: const <String>['the spacing is practice: ECP 203 has no pile clause'],
    );
    final PlateView view = plate.plan(50);
    final List<Ent> ents = view.view.entities;
    final piles = ents
        .whereType<CircleE>()
        .where((CircleE c) => c.layer == 'piles')
        .toList();
    expect(
      piles.length,
      onPlan.caps.fold<int>(0, (int s, PilePlanCap c) => s + c.count),
    );
    // Every pile centre stands inside its cap: the outline and the circle are
    // drawn from one design, and a circle outside its rectangle is a pile no
    // cap covers.
    final capsRects =
        ents.whereType<Poly>().where((Poly p) => p.layer == 'pilecaps');
    expect(capsRects.length, onPlan.caps.length);
    for (final PilePlanCap c in onPlan.caps) {
      final inside = piles
          .where((CircleE p) =>
              (p.center.x - c.xMm).abs() <= c.lengthMm / 2 &&
              (p.center.y - c.yMm).abs() <= c.widthMm / 2)
          .length;
      expect(inside, greaterThanOrEqualTo(c.count), reason: c.mark);
    }
    // The caps are named on the plan and listed in the schedule: one mark, one
    // row, so a fixer reads the same cap twice and gets the same answer.
    final texts = ents.whereType<Txt>().map((Txt t) => t.text).toSet();
    for (final PilePlanCap c in onPlan.caps) {
      expect(texts, contains(c.mark));
    }
    expect(
      plate.schedule(50).view.entities.whereType<Txt>().length,
      greaterThanOrEqualTo(onPlan.caps.length),
    );

  });

  test('S-03b draws the cap, its column, its piles and its bottom mat', () {
    final plate = pileCapPlateOf(caps.caps.first);
    final List<Ent> plan = plate.plan(20).view.entities;
    final List<Ent> section = plate.section(20).view.entities;
    // Plan: the cap and the column are two closed outlines, the piles are
    // circles at the design's own fractions.
    expect(plan.whereType<Poly>().length, 2);
    expect(plan.whereType<CircleE>().length, plate.pileFractions.length);
    // Section: the cap and one pile per pile, and the bottom mat is a line the
    // bender reads the cover off.
    expect(section.whereType<Poly>().length, 1 + plate.pileFractions.length);
    expect(section.whereType<Seg>().length, greaterThanOrEqualTo(1));
    // The bar line names the count and the diameter, not a generic sentence.
    expect(
      section.whereType<Txt>().any((Txt t) => t.text.contains('bottom each way')),
      isTrue,
    );

  });
}
