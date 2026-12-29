// A picture of S-04 and S-03b, for a human to look at.
//
// Composes each plate through the kernel at the paper the set gives it and
// writes the sheet's own SVG. A tool, not a deliverable: nothing in lib
// imports it.
import 'dart:io';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/pile_rows.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import '../test/fixtures/cover_fixture.dart';

void main() {
  final p = Project(name: 'render');
  p.setValue(kGeotechModule, 'foundingDepth', 2.0);
  p.setValue(kGeotechModule, 'gwt', 6.0);
  p.setValue(kGeotechModule, 'soilKind', SoilKind.clay.index);
  p.setValue(kGeotechModule, 'layers', <Map<String, dynamic>>[
    geotechLayerRow(fromM: 0, toM: 2, kind: SoilKind.fill, sptN: 4, gammaKnm3: 17),
    geotechLayerRow(fromM: 2, toM: 9, kind: SoilKind.clay, cuKpa: 60, gammaKnm3: 18, qAllKpa: 120),
    geotechLayerRow(fromM: 9, toM: 20, kind: SoilKind.sand, sptN: 25, phiDeg: 32, gammaKnm3: 19, qAllKpa: 200),
  ]);
  p.setValue('slab', 'fcu', 30.0);
  p.setValue('slab', 'fy', 400.0);
  p.setValue('footings', 'serviceRatio', 1.45);
  p.setValue('footings', 'cover', 75.0);
  p.setValue('pileCap', 'aggregate', 20.0);

  const columns = ColumnsConfig(coverMm: testCoverMm, 
    fcu: 30,
    fy: 400,
    topEndCase: ColumnEndCase.two,
    bottomEndCase: ColumnEndCase.two,
  );
  final design = workbookReferenceDesign(columns);
  final model = BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
  );
  final caps = pileCapsFromColumns(
    design,
    config: pileDesignConfigOf(p),
    model: model,
  );
  final onPlan = pilePlanCapsOf(model, caps.caps);
  final layoutPlate = PileLayoutPlate(
    xAtMm: pileAxisXmm(model),
    yAtMm: pileAxisYmm(model),
    caps: onPlan.caps,
    pileCapacityKn: caps.decision?.capacityKN,
    unplaced: onPlan.unplaced,
    notes: const <String>['the spacing is practice: ECP 203 has no pile clause'],
  );
  final capPlate = pileCapPlateOf(caps.caps.first);
  // ignore: avoid_print
  print('caps designed=${caps.caps.length} onPlan=${onPlan.caps.length} '
      'firstCap=${caps.caps.first.column} t=${caps.caps.first.thicknessMm} '
      'plate t=${capPlate.thicknessMm}');
  // ignore: avoid_print
  print('designed codes=${caps.caps.map((c) => c.column).join(',')}');
  // ignore: avoid_print
  print('model ids=${model.columns.map((c) => c.id).join(',')}');
  // ignore: avoid_print
  print('unplaced=${onPlan.unplaced.join(',')}');

  void render(
    String name,
    List<PlateView> Function(double) viewsAt,
    PaperSize paper,
    String title,
    String sheetNo,
  ) {
    final result = const LayoutEngine().compose(
      views: viewsAt(50),
      viewsAt: viewsAt,
      paper: Paper(size: paper),
      block: TitleBlock(
        project: 'ASTRUCT',
        title: title,
        sheetNo: sheetNo,
        revision: 'A',
      ),
    );
    if (result.sheets.isEmpty) {
      // ignore: avoid_print
      print('$name: refused: ${result.refusals.join('; ')}');
      return;
    }
    final sheet = result.sheets.first;
    final tally = <String, int>{};
    final prims = const Emitter().sheet(sheet, tally: tally);
    File('/tmp/$name.svg').writeAsStringSync(
      const SvgWriter().write(prims, sheet.paper),
    );
    final fails = const SelfCheck()
        .run(sheet, prims, tally: tally)
        .where((f) => !f.pass)
        .length;
    // ignore: avoid_print
    print('$name: ${sheet.paper.size.name} scale=${sheet.block.scale} '
        'views=${sheet.views.length} fails=$fails');
  }

  render('s04', layoutPlate.viewsAt, PaperSize.a1, 'PILE LAYOUT', 'S-04');
  render(
    's03b',
    capPlate.viewsAt,
    PaperSize.a2,
    'PILE CAP ${capPlate.mark}',
    'S-03b',
  );
}
