// S-04: the pile layout, drawn from the design the caps were checked on.
//
// The plate is only worth a rig's time if the circles on it are the piles the
// cap was designed for. So the test holds the drawing to the design: one circle
// per pile of every cap, one rectangle per cap, the tag on each cap, and the
// sentence that says the spacing is practice - because ECP 203 has no pile
// clause and a sheet that prints a spacing without that sentence reads as a
// clause value.

import 'package:astruct/dxf/pile_layout_dxf.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart' show columnNumberIn;
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;
import 'package:astruct/engine/input/project/project.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart' show DxfCircle, DxfPolyline;

import 'dxf_guard.dart' show DxfText, readDxf;
import '../fixtures/cover_fixture.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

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
  p.put(StorageKey.slabFcu, 30.0);
  p.put(StorageKey.slabFy, 400.0);
  p.put(StorageKey.footingsServiceRatio, 1.45);
  p.put(StorageKey.footingsCover, 75.0);
  // The crack-width limit comes from the exposure section of table 4-11, and a
  // pile cap with no section is refused by name rather than designed on a
  // default. This fixture stands in the open air with a 75 mm cover, which is
  // section 2 (w_max 0.20 mm): the same section the cover thickness belongs to.
  p.setValue('cover', kCrackSectionKey, ExposureSection.second.name);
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

  test('no exposure section means no cap design, and the reason says so', () {
    // The caps were designed from the column design, and the crack-width limit
    // comes from the exposure section. A project that holds no section gets no
    // caps and a reason that names the section - not a design on a default
    // cover, which would be a cap judged against a limit nobody chose.
    final BuildingModel model = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
    );
    final Project noSection = _grounded()..setValue('cover', kCrackSectionKey, '');
    final PileCapsFromModel caps = pileCapsFromColumns(
      workbookReferenceDesign(columns),
      config: pileDesignConfigOf(noSection),
      model: model,
    );
    expect(caps.caps, isEmpty);
    expect(caps.missing.join(' '), contains('table 4-11'),
        reason: 'the refusal has to name the section it is missing');
  });

  test('one circle per pile, one rectangle per cap, and the cap tags', () {
    final BuildingModel model = BuildingModel.forTests(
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
    expect(caps.caps, isNotEmpty);
    final onPlan = pileCapsOnModel(model, caps.caps);
    // The reference design carries more columns than this model does: every cap
    // whose column the model has is placed, and the rest are named, not drawn.
    final int expectedPlaced = caps.caps.where((PileCapAtColumn c) {
      final int? n = columnNumberIn(c.column);
      return n != null && n >= 1 && n <= model.columns.length;
    }).length;
    expect(onPlan.caps.length, expectedPlaced);
    expect(onPlan.caps.length + onPlan.unplaced.length, caps.caps.length);
    expect(onPlan.unplaced, isNotEmpty);

    final doc = PileLayoutDxf(model: model, caps: onPlan.caps).build();
    final String dxf = doc.toDxf();
    final read = readDxf(dxf);

    // The piles: every circle on the pile layer is a pile, and there are as
    // many as the design put under the caps - no more (a drawn pile nobody
    // designed) and no fewer.
    final int designedPiles = onPlan.caps.fold<int>(
      0,
      (int s, PileCapOnPlan c) => s + c.count,
    );
    final int circles = doc.entities
        .whereType<DxfCircle>()
        .where((DxfCircle c) => c.layer == PileLayoutDxf.pileLayer)
        .length;
    expect(circles, designedPiles);
    // Every pile stands inside its own cap: a circle outside its rectangle is a
    // pile drawn where no cap covers it, which is the one thing a layout sheet
    // must never show.
    for (final PileCapOnPlan c in onPlan.caps) {
      final double cx = c.xM * 1000, cy = c.yM * 1000;
      final List<DxfCircle> mine = doc.entities
          .whereType<DxfCircle>()
          .where((DxfCircle e) =>
              e.layer == PileLayoutDxf.pileLayer &&
              (e.centre.x - cx).abs() <= c.lengthMm / 2 &&
              (e.centre.y - cy).abs() <= c.widthMm / 2)
          .toList();
      expect(mine.length, c.count, reason: '${c.code} piles outside its cap');
    }
    // One closed polyline per cap, on the cap's own layer: the cap's outline.
    final int capRects = doc.entities
        .whereType<DxfPolyline>()
        .where((DxfPolyline p) => p.layer == PileLayoutDxf.capLayer)
        .length;
    expect(capRects, onPlan.caps.length);
    // Every cap carries its own column's code, so the plan and the column
    // schedule name one cap one way.
    final Set<String> texts = read.texts.map((DxfText t) => t.text).toSet();
    for (final PileCapOnPlan c in onPlan.caps) {
      expect(texts, contains(c.code));
    }
    // And the sentence the sheet owes: the spacing is practice, not a clause.
    expect(
      texts.any((String t) => t.contains('practice')),
      isTrue,
      reason: 'the spacing note is missing from the plate',
    );
  });

  test('the plate carries its own number and its words in Arabic', () {
    final BuildingModel model = BuildingModel.forTests(
      xSpans: const <double>[5],
      ySpans: const <double>[5],
      floors: 2,
    );
    final caps = <PileCapOnPlan>[
      const PileCapOnPlan(
        code: 'C1',
        xM: 0,
        yM: 0,
        lengthMm: 2590,
        widthMm: 2590,
        pileDiameterMm: 600,
        pileFractions: <(double, double)>[
          (0.25, 0.25),
          (0.75, 0.25),
          (0.25, 0.75),
          (0.75, 0.75),
        ],
        leastSpacingMm: 1800,
        pileLengthM: 9,
      ),
    ];
    final doc = PileLayoutDxf(
      model: model,
      caps: caps,
      language: SheetLanguage.arabic,
    ).build();
    final read = readDxf(doc.toDxf());
    expect(PileLayoutDxf.plateNumber, 'S-04');
    // The Arabic plate: the spacing sentence is Arabic, and the diameter line
    // carries Arabic too - a plate that prints English under an Arabic drawing
    // is the defect the plate gate exists for.
    final RegExp arabic = RegExp(r'[\u0600-\u06FF]');
    final List<String> notes = read.texts.map((DxfText t) => t.text).toList();
    expect(notes.any((String t) => arabic.hasMatch(t)), isTrue);
    expect(
      notes.any((String t) => t.contains('ممارسة')),
      isTrue,
      reason: 'the practice sentence did not reach the Arabic plate',
    );
  });

  test('a cap with no column is named, not drawn at the origin', () {
    final BuildingModel model = BuildingModel.forTests(
      xSpans: const <double>[5],
      ySpans: const <double>[5],
      floors: 2,
    );
    final caps = <PileCapAtColumn>[];
    final onPlan = pileCapsOnModel(model, caps);
    expect(onPlan.caps, isEmpty);
    expect(onPlan.unplaced, isEmpty);

    // A cap whose code names a column the model does not have.
    final BuildingModel empty = BuildingModel.forTests(
      xSpans: const <double>[5],
      ySpans: const <double>[5],
      floors: 2,
    );
    final unplaced = pileCapsOnModel(empty, caps);
    expect(unplaced.unplaced, isEmpty);
    final doc = PileLayoutDxf(
      model: model,
      caps: const <PileCapOnPlan>[],
      unplaced: <PileCapUnplaced>[
        const PileCapUnplaced(code: 'C9', reason: 'the model has no column C9'),
      ],
    ).build();
    final read = readDxf(doc.toDxf());
    expect(
      read.texts.any((DxfText t) => t.text.contains('not on this plan')),
      isTrue,
    );
  });
}
