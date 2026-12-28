// What paper each plate actually needs, measured on its own content.
//
// Run from `deck`: dart run tool/measure_plates.dart
//
// The register carries a paper and a scale per plate. Those are a record of a
// measurement, and a record goes stale: the ones in the register came from a
// stack that drew the plates differently, and a paper that is wrong never
// complains - the sheet prints and reads as finished. This tool is how the
// record is refreshed: it composes each plate the kernel can build at every
// standard size and prints the scale, the fill and the smallest word that size
// gives, so the register can be corrected from the number instead of from
// memory.
//
// For every plate the kernel can build, the views are composed at every
// standard paper size and the largest scale that holds them with no word under
// 2.5 mm is recorded, with the fill that scale gives. The register is then a
// measurement, not a memory of an older stack.
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';

BeamRow beam({String mark = 'B1'}) => BeamRow(
      mark: mark, spanMm: 6000, widthMm: 300, depthMm: 600, coverMm: 40,
      stirrupDiameterMm: 8, stirrupSpacingMm: 150, stirrupLegs: 2,
      bottomBars: const <BeamBarSet>[
        BeamBarSet(mark: '1', diameterMm: 16, count: 4, role: 'bottom'),
      ],
      topBarsSupport: const <BeamBarSet>[
        BeamBarSet(mark: '2', diameterMm: 16, count: 3, role: 'top', lengthMm: 1500),
      ],
      topBarLengthMm: 1500,
    );

const ColumnRow column = ColumnRow(
  mark: 'C1', widthMm: 400, depthMm: 600, coverMm: 40,
  bars: <ColumnBarSet>[
    ColumnBarSet(mark: '1', diameterMm: 16, count: 8, role: 'main'),
  ],
  tieDiameterMm: 8, tieSpacingMm: 200, tieLegs: 3,
);

const SlabRow slab = SlabRow(
  mark: 'S1', shortSpanMm: 4000, longSpanMm: 6000, thicknessMm: 160,
  coverMm: 20,
  bars: <SlabBarLine>[
    SlabBarLine(mark: '1', diameterMm: 12, spacingMm: 150, direction: 'x', role: 'bottom main'),
    SlabBarLine(mark: '2', diameterMm: 12, spacingMm: 150, direction: 'y', role: 'bottom main'),
  ],
);

({StairInput input, StairDetail detail, StairSpaceResult space}) stair() {
  final project = Project(name: 'ST1', modules: {'model': {'storeyHeightM': 3.2}});
  const spaceInput = StairSpaceInput(openingLengthMm: 3900, openingWidthMm: 2400,
      unitsPerFloor: 2, stairWidthMm: 1100, waistMm: 100, finishesMm: 30,
      landingThicknessMm: 100);
  final space = StairSpaceSolver.solve(spaceInput, project: project);
  final input = StairInput(
    goingMm: space.treadMm, riserMm: space.riserMm,
    goingsPerFlight: space.risersPerFlight.first - 1,
    flightWidthM: space.widthMm / 1000, centrelineMm: space.flightRunMm,
    thicknessMm: 100, fcu: 30, fy: 420, coverMm: 25, barMm: 12, bearingMm: 200,
    restraint: StairRestraint.simplySupported, loading: StairLoading.static,
    finishesKnm2: 1.5, liveKnm2: 3.0);
  final detail = StairDetailer.detail(spaceInput: spaceInput, base: input, space: space);
  return (input: input, detail: detail, space: space);
}

void report(String plate, List<PlateView> views, {double? askedScale}) {
  final results = <String>[];
  for (final size in <PaperSize>[PaperSize.a4, PaperSize.a3, PaperSize.a2, PaperSize.a1, PaperSize.a0]) {
    final r = const LayoutEngine().compose(
      views: views,
      paper: Paper(size: size),
      block: TitleBlock(project: 'P', title: plate, sheetNo: 'S-XX'),
    );
    if (r.sheets.isEmpty) {
      results.add('${size.code}: refused');
      continue;
    }
    final s = r.sheets.first;
    results.add('${size.code}: ${s.scaleLabel} fill ${(s.fillRatio * 100).toStringAsFixed(0)}% '
        'word ${s.smallestPrintedTextMm.toStringAsFixed(2)} mm '
        '${r.sheets.length > 1 ? '(${r.sheets.length} sheets)' : ''}');
  }
  print('$plate (${views.length} views)');
  for (final r in results) {
    print('   $r');
  }
}

void main() {
  const bridge = PlateBridge();
  final s = stair();
  final plates = <String, List<PlateView>>{
    'S-08 BEAM DETAILS': bridge.beamSheet(rows: <BeamRow>[beam()], sheetNo: 'S-08').plates.first.viewsAt(20),
    'S-06 COLUMN DETAILS': bridge.columnSheet(rows: const <ColumnRow>[column], sheetNo: 'S-06').plates.first.viewsAt(5),
    'S-09 SLAB PLAN': bridge.slabPlate(row: slab, sheetNo: 'S-09').plates.first.viewsAt(20),
    'S-10 STAIR': StairPlate(mark: 'ST1', input: s.input, detail: s.detail, space: s.space, projectName: 'ST1').views(),
  };
  plates.forEach((k, v) => report(k, v));
}
