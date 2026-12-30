// S-04 and S-03b as the kernel composes them: the layout and one cap's detail.
//
// The register said both were not applicable while the building had no pile cap.
// It has them now, so both plates exist and both have to pass the kernel's own
// checks: a sheet that composes but fails its self-check is a sheet that prints
// with a word under a bar or a number on a grid line, which is what the check
// is for.

import 'package:astruct/data/reference_project.dart' as data;
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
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
  // The building the app itself opens, not one made up for this test: the loads
  // and the grades come with it, so the columns are designed on the model's own
  // twelve. `workbookReferenceDesign` says of itself that it is a reference for
  // comparison, not a design from the analysis - and a layout drawn from it
  // stood six caps on columns this building does not have.
  final p = data.referenceProject();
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
  p.put(StorageKey.slabFcu, 30.0);
  p.put(StorageKey.slabFy, 400.0);
  // The service-to-factored ratio is computed from the loads, and this fixture
  // enters no loads: the design would refuse for a ratio nobody stated. So the
  // ratio is stated here as the engineer's own, through the override the engine
  // reads - serviceRatioOverride is the flag that makes it win - and not
  // through the retired footings/serviceRatio key, which nothing reads.
  // A declared assumption, not a measurement: 1.45 is the ratio this test was
  // written with, and it is the one the caps below were designed on.
  p.put(StorageKey.footingsServiceRatio, 1.45);
  p.put(StorageKey.footingsServiceRatioOverride, true);
  p.put(StorageKey.footingsCover, 75.0);
  p.put(StorageKey.pileCapAggregate, 20.0);
  return p;
}

void main() {
  const columns = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
    fcu: 30,
    fy: 400,
    topEndCase: ColumnEndCase.two,
    bottomEndCase: ColumnEndCase.two,
  );
  final BuildingModel model = BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
  );
  final ColumnsConfig config = columnsConfigOf(
    model: model,
    project: _grounded(),
    fcu: 30,
    fy: 400,
  );
  final design =
      modelColumnDesign(model, lateralCasesOf(_grounded()).cases, config);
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
    // Section: the cap and one pile per pile, and the bottom mat is a dot per
    // bar at the cover, so the section can be counted from as well as read.
    expect(section.whereType<Poly>().length, 1 + plate.pileFractions.length);
    final List<CircleE> dots =
        section.whereType<CircleE>().where((CircleE c) => c.layer == 'bars').toList();
    expect(dots.length, greaterThanOrEqualTo(plate.barsX));
    // Every dot sits one cover plus half a bar up from the soffit: the number
    // the section exists to state.
    for (final CircleE d in dots.where((CircleE c) => c.center.y < plate.thicknessMm / 2)) {
      expect(d.center.y - plate.bottomBarMm / 2,
          closeTo(plate.coverMm, 1e-6));
    }
    // The bar line names the count and the diameter, not a generic sentence.
    expect(
      section.whereType<Txt>().any((Txt t) => t.text.contains('bottom each way')),
      isTrue,
    );

  });

  /// Every scale the composer may try, checked on the drawing that came out.
  ///
  /// The overlap and the line-through-a-word checks are the two the composer
  /// refuses a sheet for, and a generator that passes at 1:50 and fails at 1:20
  /// is a plate that prints once and not the next time. The layout here is the
  /// view placed on its own paper: what is measured is the drawing, not a
  /// sheet the composer happened to pick.
  void expectCleanInk(PlateView view, double d) {
    final BBox b = view.view.bounds;
    final double w = view.extentW / d, h = view.extentH / d;
    final layout = SheetLayout(
      paper: const Paper(size: PaperSize.a0),
      block: const TitleBlock(
        project: 'ASTRUCT',
        title: 'PILE LAYOUT',
        sheetNo: 'S-04',
      ),
      views: <PlacedView>[
        PlacedView(
          view: view,
          scaleDenominator: d,
          box: BBox(0, 0, w, h),
          map: PaperMap(
            origin: const Pt(100, 100),
            modelMin: b.lowerLeft - Pt(view.padMm, view.padMm),
            scale: d,
          ),
          titleBox: BBox(0, -1, w, 0),
        ),
      ],
      sheetNumber: 1,
      sheetCount: 1,
      sheetLabel: 'S-04',
    );
    final tally = <String, int>{};
    final prims = const Emitter().sheet(layout, tally: tally);
    final findings = const SelfCheck().run(layout, prims, tally: tally);
    for (final Finding f in findings) {
      if (f.check == 'no word sits on another word' ||
          f.check == 'no word sits on a line') {
        expect(f.pass, isTrue, reason: 'at 1:${d.toStringAsFixed(0)}: ${f.detail}');
      }
    }
  }

  test('no word sits on a word or a line at any scale the composer tries', () {
    final plate = PileLayoutPlate(
      xAtMm: pileAxisXmm(model),
      yAtMm: pileAxisYmm(model),
      caps: onPlan.caps,
      pileCapacityKn: caps.decision?.capacityKN,
      notes: const <String>['the spacing is practice: ECP 203 has no pile clause'],
    );
    for (double d = 20; d <= 200; d += 10) {
      expectCleanInk(plate.plan(d), d);
      expectCleanInk(plate.schedule(d), d);
    }
  });

  test('the cap detail keeps its words apart at every scale', () {
    final plate = pileCapPlateOf(caps.caps.first);
    for (double d = 20; d <= 200; d += 10) {
      expectCleanInk(plate.plan(d), d);
      expectCleanInk(plate.section(d), d);
    }
  });

  test('the pile plates export as one set, with the place in the set printed', () {
    // The set the plates page writes: the layout and the cap detail together.
    // A set of more than one sheet carries each sheet's place, and the place
    // goes in the SHEET field - printed as its own sentence at the bottom of
    // the block it landed on the rule of the CHECKED row and the self-check
    // refused the sheet.
    final PileLayoutPlate layout = PileLayoutPlate(
      xAtMm: pileAxisXmm(model),
      yAtMm: pileAxisYmm(model),
      caps: onPlan.caps,
      pileCapacityKn: caps.decision?.capacityKN,
      unplaced: onPlan.unplaced,
    );
    final PileCapPlate detail = pileCapPlateOf(caps.caps.first);
    final ExportResult out = const PlateExporter().write(<BridgePlate>[
      BridgePlate(
        viewsAt: layout.viewsAt,
        block: const TitleBlock(
          project: 'ASTRUCT',
          title: 'PILE LAYOUT',
          sheetNo: 'S-04',
        ),
      ),
      BridgePlate(
        viewsAt: detail.viewsAt,
        block: const TitleBlock(
          project: 'ASTRUCT',
          title: 'PILE CAP C1',
          sheetNo: 'S-03b',
        ),
      ),
    ]);
    expect(out.refusals, isEmpty);
    expect(out.pdfs.length, 2);
    expect(out.dxfs.length, 2);
    // The place in the set is printed in the SHEET field, beside the number:
    // the block has no free row to give a sentence of its own.
    final LayoutResult laid = const LayoutEngine().composeSet(
      plates: <PlateRequest>[
        PlateRequest(
          views: layout.viewsAt(50),
          viewsAt: layout.viewsAt,
          block: const TitleBlock(
            project: 'ASTRUCT',
            title: 'PILE LAYOUT',
            sheetNo: 'S-04',
          ),
        ),
        PlateRequest(
          views: detail.viewsAt(20),
          viewsAt: detail.viewsAt,
          block: const TitleBlock(
            project: 'ASTRUCT',
            title: 'PILE CAP C1',
            sheetNo: 'S-03b',
          ),
        ),
      ],
      paper: const Paper(size: PaperSize.a2),
    );
    expect(laid.sheets.length, 2);
    final List<String> words = <String>[
      for (final SheetLayout sheet in laid.sheets)
        for (final Prim p in const Emitter().sheet(sheet, tally: <String, int>{}))
          if (p.text != null) p.text!,
    ];
    expect(words, contains('S-04 (1 OF 2)'));
    expect(words, contains('S-03b (2 OF 2)'));
  });
}
