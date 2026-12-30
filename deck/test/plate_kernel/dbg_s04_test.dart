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
import '../fixtures/cover_fixture.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _grounded() {
  final p = Project(name: 'g');
  p.setValue(kGeotechModule, 'foundingDepth', 2.0);
  p.setValue(kGeotechModule, 'gwt', 6.0);
  p.setValue(kGeotechModule, 'soilKind', SoilKind.clay.index);
  p.setValue(kGeotechModule, 'layers', <Map<String, dynamic>>[
    geotechLayerRow(fromM: 0, toM: 2, kind: SoilKind.fill, sptN: 4, gammaKnm3: 17),
    geotechLayerRow(fromM: 2, toM: 9, kind: SoilKind.clay, cuKpa: 60, gammaKnm3: 18, qAllKpa: 120),
    geotechLayerRow(fromM: 9, toM: 20, kind: SoilKind.sand, sptN: 25, phiDeg: 32, gammaKnm3: 19, qAllKpa: 200),
  ]);
  p.put(StorageKey.slabFcu, 30.0);
  p.put(StorageKey.slabFy, 400.0);
  p.put(StorageKey.footingsServiceRatio, 1.45);
  p.put(StorageKey.footingsCover, 75.0);
  p.put(StorageKey.pileCapAggregate, 20.0);
  return p;
}

void main() {
  test('dbg s04 ink', () {
    const columns = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, fcu: 30, fy: 400, topEndCase: ColumnEndCase.two, bottomEndCase: ColumnEndCase.two);
    final model = BuildingModel.forTests(xSpans: const [5, 5, 5], ySpans: const [6, 6], floors: 5);
    final design = workbookReferenceDesign(columns);
    final caps = pileCapsFromColumns(design, config: pileDesignConfigOf(_grounded()), model: model);
    final onPlan = pilePlanCapsOf(model, caps.caps);
    final plate = PileLayoutPlate(
      xAtMm: pileAxisXmm(model),
      yAtMm: pileAxisYmm(model),
      caps: onPlan.caps,
      pileCapacityKn: caps.decision?.capacityKN,
      notes: const ['the spacing is practice: ECP 203 has no pile clause'],
    );
    for (final d in <double>[20, 50, 100, 200]) {
      final PlateView v = plate.plan(d);
      final BBox b = v.view.bounds;
      final double w = v.extentW / d, h = v.extentH / d;
      final placed = PlacedView(
        view: v,
        scaleDenominator: d,
        box: BBox(0, 0, w, h),
        map: PaperMap(
          origin: const Pt(100, 100),
          modelMin: b.lowerLeft - Pt(v.padMm, v.padMm),
          scale: d,
        ),
        titleBox: BBox(0, -1, w, 0),
      );
      final layout = SheetLayout(
        paper: const Paper(size: PaperSize.a0),
        block: const TitleBlock(project: 'A', title: 'PILE LAYOUT', sheetNo: 'S-04'),
        views: <PlacedView>[placed],
        sheetNumber: 1,
        sheetCount: 1,
        sheetLabel: 'S-04',
      );
      final tally = <String, int>{};
      final prims = const Emitter().sheet(layout, tally: tally);
      final bad = const SelfCheck()
          .run(layout, prims, tally: tally)
          .where((f) => !f.pass)
          .toList();
      // ignore: avoid_print
      print('D=$d bad=${bad.length}');
      for (final f in bad) {
        // ignore: avoid_print
        print('   ${f.check}: ${f.detail}');
      }
    }
  });
}
