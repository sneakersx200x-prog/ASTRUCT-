// The ribbed panel the screen designs and the ribbed panel the schedule will
// count are one panel: the model path hands the engine the same numbers the
// screen hands it.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/ribbed_slab.dart';
import 'package:astruct/engine/design/slab/slab_ribbed_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/plate_kernel/bridge/bar_rows.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project({num? type}) {
  final p = Project(name: 'بلاطة مفرغة');
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 420);
  p.put(StorageKey.coverSlab, 25);
  p.put(StorageKey.slabBarDia, 12);
  p.put(StorageKey.slabThickness, 300);
  p.put(StorageKey.slabRibSpacingMm, 500);
  p.put(StorageKey.slabRibWidthMm, 120);
  p.put(StorageKey.slabToppingMm, 60);
  p.put(StorageKey.slabRibDepthMm, 300);
  p.put(StorageKey.slabToppingBarMm, 10);
  if (type != null) p.put(StorageKey.slabType, type);
  return p;
}

BuildingModel _model(Project p, {List<double> x = const <double>[4], List<double> y = const <double>[5]}) =>
    BuildingModel.forTests(
      xSpans: x,
      ySpans: y,
      floors: 1,
      slabThicknessM: 0.30,
      loads: const LoadModel(
        slabThicknessM: 0.30,
        concreteKnm3: 25,
        sdlKnm2: 7.0,
        liveKnm2: 4.0,
        deadFactor: 1.4,
        liveFactor: 1.6,
        wallKnm2: 0,
        wallHeightM: 0,
      ),
      inputs: ProjectInputs(project: p),
    );

void main() {
  test('a ribbed project designs its panels from the project numbers', () {
    final p = _project(type: 1);
    final m = _model(p);
    final RibbedPanels panels = ribbedPanelsForModel(m);
    expect(panels.missing, isEmpty);
    expect(panels.refused, isEmpty);
    expect(panels.panels.length, 1);

    final RibbedPanel one = panels.panels.first;
    // The same numbers, handed to the engine directly: the model path is not a
    // second design, it is the same one.
    final RibbedPanelDesign direct = ribbedPanelDesign(
      dimensions: const RibbedDimensions(
        kind: RibbedKind.ribbed,
        ribSpacingMm: 500,
        ribWidthMm: 120,
        toppingMm: 60,
        depthMm: 300,
      ),
      shortSpanM: 4,
      longSpanM: 5,
      wuKnm2: m.loads.factoredKnm2!,
      liveLoadKnm2: m.loads.liveKnm2!,
      flangeComplete: true,
      toppingMm: 60,
      coverMm: 25,
      barMm: 12,
      fcu: 30,
      fy: 420,
      // The workbook designs every ribbed panel one way whatever its shape.
      // The app takes the ratio of 6-2-1-2 p.6-4: this bay is 1.27 on the
      // clear spans, so the panel is two-way and the direct call has to say so
      // for the two to be the same design.
      oneWay: one.inputs.longSpanM > 2 * one.inputs.shortSpanM,
    );
    expect(one.design.oneWay, isFalse,
        reason: 'a 3.75 x 4.75 m bay is two-way by 6-2-1-2 p.6-4');
    expect(one.design.rib!.asRequiredMm2.toStringAsFixed(3),
        direct.rib!.asRequiredMm2.toStringAsFixed(3));
    expect(one.design.topping!.asFlexureMm2PerM.toStringAsFixed(3),
        direct.topping!.asFlexureMm2PerM.toStringAsFixed(3));
    expect(one.design.curtailment!.developmentMm.toStringAsFixed(3),
        direct.curtailment!.developmentMm.toStringAsFixed(3));
    // 6-2-2-2's transverse ribs stand in for the ribs a one-way panel does not
    // have the other way. This panel has them, so it is asked for none - and
    // the caveat says which clause is being set aside and why, rather than
    // leaving an empty row that reads as missing steel.
    expect(one.design.transverse!.count, 0);
    expect(
        one.design.caveats
            .any((String c) => c.contains('6-2-2-2') && c.contains('ONE-WAY')),
        isTrue);
  });

  test('a waffle project designs the same panels as a waffle', () {
    final panels = ribbedPanelsForModel(_model(_project(type: 2)));
    expect(panels.panels.length, 1);
    expect(panels.panels.first.inputs.kind, RibbedKind.waffle);
    // A waffle states its spacing between centres, so the clear space the
    // engine designs the slab between ribs with is S - b.
    expect(panels.panels.first.inputs.dimensions.clearSpaceMm, 380);
  });

  test('a solid project has no ribbed panel and nothing missing', () {
    final panels = ribbedPanelsForModel(_model(_project(type: 0)));
    expect(panels.panels, isEmpty);
    expect(panels.missing, isEmpty);
    expect(panels.refused, isEmpty);
  });

  test('a ribbed project with a dimension missing names it', () {
    final p = _project(type: 1)..take(StorageKey.slabToppingMm);
    final panels = ribbedPanelsForModel(_model(p));
    expect(panels.panels, isEmpty);
    expect(panels.missing, contains('toppingMm'));
  });

  test('the ribbed panel puts its bars in the general schedule, and the solid '
      'panel rows are not there beside them', () {
    final p = _project(type: 1);
    final m = _model(p);
    final List<String> refusals = <String>[];
    final List<BarRow> rows = barRowsForModel(m, p, refusals: refusals);

    final RibbedPanel one = ribbedPanelsForModel(m).panels.first;
    // The ribs span the short side and are spread over the long one, so the
    // count is read on the long side - the side they are spaced along.
    final int ribs = ribCountAcross(
      widthMm: one.inputs.longSpanM * 1000,
      pitchMm: one.design.dimensions.clearSpaceMm +
          one.design.dimensions.ribWidthMm,
    );
    final BarRow rib = rows.firstWhere((BarRow r) => r.mark.endsWith('-RB1'),
        orElse: () => throw StateError('no rib bottom row: $refusals'));
    expect(rib.diameterMm, 12);
    expect(rib.count, one.design.curtailment!.barsRequired * ribs,
        reason: 'the schedule counts the bars the design asked for, once per '
            'rib');
    expect(rib.cutLengthMm,
        greaterThan(one.inputs.shortSpanM * 1000),
        reason: 'a bar that runs the span is longer than the span');

    // The topping has its own bar (10 mm) and the clause's ceiling on the
    // spacing: 90 mm2/m at a 10 mm bar asks 872 mm centres, and 6-2-1-3-4-a
    // printed p.6-9 caps it at 200.
    final BarRow topping =
        rows.firstWhere((BarRow r) => r.mark.endsWith('-RT1'));
    expect(topping.diameterMm, 10,
        reason: 'the topping bar is the topping field, not the rib bar');
    expect(topping.spacingMm, 200);
    expect(topping.count, (one.inputs.longSpanM * 1000 / 200).floor() + 1);

    // A ribbed building's slabs are ribbed: the solid panel rows would count a
    // slab that is not in the building.
    expect(rows.where((BarRow r) => r.mark == 'B1'), isEmpty);
  });

  test('a two-way panel carries a long-direction rib in the schedule and no '
      'transverse rib', () {
    final p = _project(type: 1);
    final m = _model(p);
    final RibbedPanel one = ribbedPanelsForModel(m).panels.first;
    expect(one.design.oneWay, isFalse);
    final List<BarRow> rows = barRowsForModel(m, p);

    // The second direction is a real row, not a note: its mark is -LB1 so a
    // two-way panel's schedule cannot be read as a one-way panel's with a
    // different number in it.
    final BarRow lb1 = rows.firstWhere((BarRow r) => r.mark.endsWith('-LB1'),
        orElse: () => throw StateError('no long-direction rib row: '
            '${rows.map((BarRow r) => r.mark).toList()}'));
    final int ribsLong = ribCountAcross(
      widthMm: one.inputs.shortSpanM * 1000,
      pitchMm: one.design.dimensions.clearSpaceMm +
          one.design.dimensions.ribWidthMm,
    );
    final int perRib =
        (one.design.longRib!.asRequiredMm2 / (math.pi * 12 * 12 / 4)).ceil();
    expect(lb1.count, perRib * ribsLong);
    expect(lb1.diameterMm, 12);
    expect(lb1.cutLengthMm, greaterThan(one.inputs.longSpanM * 1000),
        reason: 'the long rib runs the long span');
    expect(lb1.uncounted, isNull);

    // 6-2-2-2's transverse rib belongs to the one-way slab, so a two-way panel
    // is asked for none and the row is absent rather than empty.
    expect(rows.where((BarRow r) => r.mark.endsWith('-TR1')), isEmpty);
  });

  test('a topping with no bar of its own is not counted, and says so', () {
    final p = _project(type: 1)..take(StorageKey.slabToppingBarMm);
    final m = _model(p);
    final List<String> refusals = <String>[];
    final List<BarRow> rows = barRowsForModel(m, p, refusals: refusals);
    // One row, and it is an UNCOUNTED one. The schedule names the row it could
    // not count instead of printing nothing there: a blank reads as a building
    // with no steel in it, which is a different claim from "this bar was not
    // entered". (The uncounted row arrived in 648fccc; this test still asked
    // for silence.)
    final List<BarRow> rt1 =
        rows.where((BarRow r) => r.mark.endsWith('-RT1')).toList();
    expect(rt1, hasLength(1));
    expect(rt1.single.uncounted, isNotNull);
    expect(rt1.single.uncounted, contains('the topping bar is not entered'));
    expect(rt1.single.count, 0, reason: 'no bar is counted for the topping');
    expect(
        refusals.any((String r) =>
            r.startsWith('S1-RT1') && r.contains('the topping bar is not entered')),
        isTrue,
        reason: 'the refusal names the missing field: $refusals');
  });

  test('the panel weighs the same on the page, in the schedule and in the bill',
      () {
    final p = _project(type: 1);
    final m = _model(p);
    final RibbedPanel one = ribbedPanelsForModel(m).panels.first;

    // 1. The page: the sum of the panel's own rows.
    final double page = ribbedPanelSteelKg(one);

    // 2. The schedule: the same rows, printed as the general schedule's bars.
    const double kgPerMm2M = 0.00785;
    final List<BarRow> bars = barRowsForModel(m, p);
    final double table = bars
        .where((BarRow r) => r.element == one.id)
        .fold<double>(0, (double a, BarRow r) =>
            a +
            r.count *
                (r.cutLengthMm / 1000) *
                kgPerMm2M *
                math.pi *
                r.diameterMm *
                r.diameterMm /
                4);

    // 3. The bill: the slab marks the reading carries.
    final ProjectReading reading = ProjectReading.read(project: p, model: m);
    final double bill = reading.schedule!.slabMarks
        .where((SlabMark k) => k.panel == one.id)
        .fold<double>(0, (double a, SlabMark k) => a + k.row.weightKg);

    // ignore: avoid_print
    print('ACCEPT page=${page.toStringAsFixed(3)} table=${table.toStringAsFixed(3)} '
        'bill=${bill.toStringAsFixed(3)}');
    expect(page, greaterThan(0));
    expect(table, closeTo(page, 0.01), reason: 'the schedule and the page differ');
    expect(bill, closeTo(page, 0.01), reason: 'the bill and the page differ');
  });

  test('two panels of different spans weigh different steel', () {
    final p = _project(type: 1);
    final m = _model(p, x: const <double>[4, 5], y: const <double>[5]);
    final RibbedPanels panels = ribbedPanelsForModel(m);
    expect(panels.panels.length, 2);
    final double a = ribbedPanelSteelKg(panels.panels[0]);
    final double b = ribbedPanelSteelKg(panels.panels[1]);
    // ignore: avoid_print
    print('PANELS ${panels.panels[0].id}=${a.toStringAsFixed(2)} '
        '${panels.panels[1].id}=${b.toStringAsFixed(2)}');
    // The spans the model carries are the bays between grid lines; the rib
    // spans the clear distance between the beams standing on them, so the
    // clear span is the bay less the beam's width (0.25 m by default).
    expect(panels.panels[0].inputs.shortSpanM, closeTo(3.75, 1e-9));
    expect(panels.panels[1].inputs.shortSpanM, closeTo(4.75, 1e-9));
    expect(a, isNot(closeTo(b, 0.01)),
        reason: 'a 4 m panel and a 5 m panel weighing the same means the number '
            'is a project total printed per panel, not a panel weight');
  });
}
