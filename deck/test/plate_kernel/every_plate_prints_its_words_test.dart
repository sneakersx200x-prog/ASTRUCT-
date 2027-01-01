// Every plate prints its words at a size a person can read.
//
// The beam detail sheet went out printing its smallest word at 0.25 mm against
// a 2.0 mm floor - a tenth of the size - because the sections were drawn at
// 1:5 and placed on a 1:20 sheet. Nothing measured the paper that came out, so
// nothing caught it. This is that measurement, over every plate the bridge can
// build from one project, on the paper the register holds for it.
//
// The floor is 2.0 mm and not the composer's 2.5 mm: 2.5 is what a plate aims
// at, and 2.0 is where a word stops being readable on a printed sheet. A plate
// that fails this is not a plate.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/state/app_state.dart';

const double kReadableMm = 2.0;

Project _project() => Project(
  name: 'x',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{
      'fireHours': 2,
      'aggregate': 'carbonate',
      'prestressed': 'no',
      'exposure': 'carbonation',
      'slab': 25,
      // The wall engine refuses a wall whose cover has no exposure section
      // behind it, and this project entered none: S-11 built no plate and the
      // wall test measured nothing for as long as that was true. Section 1 is
      // the one the reference project's own members sit in.
      'crackSection': 'first',
      // The cover the column is designed with, Table 4-13: the design refuses
      // without it and names it, rather than reading the column's cover off a
      // table entry nobody chose. 25 mm is the slab module's own cover.
      'column': 25,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.5,
      'plaster': 0.5,
      'partitions': 1.0,
      'extra': 0.5,
      'roofFinishes': 1.5,
      'live': 2.0,
      'roofLive': 1.5,
    },
    'walls': <String, dynamic>{
      'dc': 16,
      'ka': 1.0,
      'cbd': 1.0,
      'verticalBarMm': 12,
      'verticalSpacingMm': 200,
      'horizontalBarMm': 10,
      'horizontalSpacingMm': 200,
      'rhoPct': 0.25,
      'rows': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'W1', 'x0': 0.0, 'y0': 0.0, 'x1': 8.0, 'y1': 0.0,
          't': 200.0, 'h': 3100.0, 'level': 0,
        },
      ],
      'loads': <String, dynamic>{
        'W1': <String, dynamic>{'qU': 40.0, 'pu': 500.0, 'm2': 30.0, 'm1': 10.0},
      },
    },
    // The footings the plate draws are designed from these numbers, and this
    // project entered none of them: `footingInputsForModel` refused and said
    // so, in seven reasons, while the plate came back empty. The refusal was
    // right - a pad sized on a stand-in is a pad for another site - and the
    // plate was never the thing that was missing. These are the same sample
    // entries the reference building carries, each with its source:
    'soil': <String, dynamic>{
      // 250 kN/m2 is the reference building's allowable pressure, the
      // preliminary figure its soil page starts from; the real number is the
      // lowest q_all of the layers in the soil report.
      'bearing': 250.0,
      // 1.5 m below ground: the depth the reference building founds at, and
      // the overburden the net pressure is taken with.
      'foundingDepth': 1.5,
      // 18 kN/m3, the unit weight the reference building's soil is weighed at.
      'unitWeight': 18.0,
    },
    'footings': <String, dynamic>{
      'fcu': 30,           // the concrete the model's own slab module states
      'fy': 420,           // the steel the slab module states
      'soilDensity': 18.0, // the soil module's unit weight, one number
      'concreteDensity': 25.0, // normal-weight concrete, 24-25 kN/m3
    },
    'model': <String, dynamic>{
      'xSpans': <double>[4, 4],
      'ySpans': <double>[5],
      'floors': 5,
      'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.15,
      // The column's ends, cl 6-4-5-1 p.6-45: case 1, monolithic with beams at
      // least the column side deep, which is what this model's 600 mm beams on
      // a 400 mm column are. Without it the column has no effective length and
      // no base numbers for a footing to take.
      'columnEndCase': 1,
      // Unbraced both ways: this is a bare frame with no walls carrying the
      // horizontal force, and the engine refuses to read the slenderness cap
      // from a guess.
      'columnBraceX': 2,
      'columnBraceY': 2,
    },
  },
);

const BeamSection _section = BeamSection(
  widthMm: 300,
  depthMm: 600,
  coverMm: 40,
  bottomBarMm: 16,
  bottomCount: 4,
  topBarMm: 16,
  topCount: 3,
  stirrupMm: 8,
  stirrupSpacingMm: 150,
  stirrupLegs: 2,
);

void main() {
  late Project project;
  late BuildingModel model;

  setUpAll(() {
    project = _project();
    final AppState state = AppState(isAr: false, webFonts: false);
    state.openProject(project);
    model = state.model!;
  });

  /// One plate measured on the paper the register holds for it, or a refusal
  /// that names why there is no plate. A plate that does not exist is not a
  /// plate that fails this test.
  void checkPlate(String sheetNo, List<BridgePlate> plates,
      {List<String> why = const <String>[]}) {
    // A plate that does not exist is not a plate that passes.
    //
    // This returned in silence, and S-11 returned here: the sample project
    // carries no `cover/crackSection`, the wall engine refused the wall by name
    // ("The walls are not computed: cover is not entered"), and the test that
    // exists to hold every plate's words to a readable size measured nothing on
    // the wall plate at all. A check that passes on an empty list is worse than
    // no check: it reports a plate as read when there is no plate.
    expect(plates, isNotEmpty,
        reason: '$sheetNo built no plate, so this test measured nothing. A '
            'plate the register records as built that cannot be built from '
            'this project is a refusal to report, not a pass'
            '${why.isEmpty ? '' : ': ${why.join('; ')}'}');
    final PaperSize paper =
        _paperOf(PlateRegister.byNumber(sheetNo)?.measuredPaper);
    final ExportResult out = const PlateExporter().write(plates, size: paper);
    // A plate the register records as built has one honest answer: it
    // composes, and every word on it is readable. A refusal is a failure here
    // too - an escape hatch for refusals is what let a beam detail go out at
    // 0.25 mm, because a plate that refuses and a plate that composes
    // unreadably are the same defect seen from two sides.
    expect(out.ok, isTrue,
        reason: '$sheetNo does not compose on ${paper.code}: '
            '${out.refusals.join("; ")}');
    for (final SheetLayout sheet in out.sheets) {
      expect(
        sheet.smallestPrintedTextMm,
        greaterThanOrEqualTo(kReadableMm - 1e-6),
        reason: 'sheet ${sheet.sheetLabel} of $sheetNo prints its smallest '
            'word at ${sheet.smallestPrintedTextMm.toStringAsFixed(2)} mm',
      );
    }
  }

  test('the beam plates print their words', () {
    final List<BeamRow> rows = beamRowsFromModel(
      model,
      section: (BeamLine l) => _section,
    );
    checkPlate('S-08', const PlateBridge().beamSheet(
        project: referenceProject().name,rows: rows, sheetNo: 'S-08').plates);
  });

  test('the footing plate prints its words', () {
    final List<String> why = <String>[];
    final BridgeResult built = const PlateBridge().footingSheet(
      footings: footingInputsForModel(model, project, refusals: why),
      sheetNo: 'S-03A',
      project: project.name,
    );
    checkPlate('S-03A', built.plates, why: why);
  });

  test('the slab plates print their words', () {
    final List<String> why = <String>[];
    final List<BridgeResult> slabs = <BridgeResult>[
      for (final SlabRow row in slabRowsFromModel(model, refusals: why))
        const PlateBridge().slabPlate(
        project: referenceProject().name,row: row, sheetNo: 'S-09B'),
    ];
    // An empty list of rows would run no assertion at all, which is the same
    // silent pass one level up: the loop would simply not execute.
    expect(slabs, isNotEmpty,
        reason: 'S-09B: slabRowsFromModel returned no row, so this test '
            'measured nothing${why.isEmpty ? ' and the builder gave no '
                'reason either' : ': ${why.join('; ')}'}');
    for (final BridgeResult b in slabs) {
      checkPlate('S-09B', b.plates, why: why);
    }
  });

  test('the wall plate prints its words', () {
    final BridgeResult built = const PlateBridge().wallSheetFromProject(
      project: project,
      model: model,
      sheetNo: 'S-11',
    );
    checkPlate('S-11', built.plates, why: built.refusals);
  });

  // The root of the 0.25 mm beam detail: a view drawn at one scale and placed
  // at another prints its words at the ratio between them. The composer now
  // places every view at the scale it was built for, and the sheet prints each
  // scale it used. This is the invariant, measured on the composed sheet.
  test('every placed view keeps the scale it was drawn at', () {
    final List<BridgePlate> plates = <BridgePlate>[
      ...const PlateBridge().beamSheet(
        project: referenceProject().name,
        rows: beamRowsFromModel(model, section: (BeamLine l) => _section),
        sheetNo: 'S-08',
      ).plates,
      for (final SlabRow row in slabRowsFromModel(model))
        ...const PlateBridge().slabPlate(
        project: referenceProject().name,row: row, sheetNo: 'S-09B').plates,
    ];
    final ExportResult out =
        const PlateExporter().write(plates, size: PaperSize.a2);
    expect(out.ok, isTrue, reason: out.refusals.join('; '));
    for (final SheetLayout sheet in out.sheets) {
      for (final PlacedView p in sheet.views) {
        expect(
          p.scaleDenominator,
          p.view.view.scaleDenominator,
          reason: 'sheet ${sheet.sheetLabel}: "${p.view.label}" is drawn at '
              '1:${p.view.view.scaleDenominator} and was placed at '
              '1:${p.scaleDenominator}, so its words print at '
              '${(p.view.smallestTextMm / p.scaleDenominator).toStringAsFixed(2)} mm',
        );
      }
      // And the block says which scales, not that there are some.
      expect(sheet.scaleLabel, isNot(contains('AS SHOWN')));
      if (sheet.views.length > 1) {
        expect(sheet.scaleLabel, contains(':'));
      }
    }
  });


  // A shop drawing carries a table beside its drawings. This was impossible:
  // the composer refused any sheet that mixed a not-to-scale view with a scaled
  // one, so a beam sheet was either a table or a drawing, never the page a
  // reader works from. The case is held here because it is the one that used to
  // be refused, and because the failure it hides is quiet: a table under a
  // sheet's single scale is a number a reader would measure a length off.
  test('a table and a section share one sheet, and the table says it is not to scale', () {
    final Project pr = _project();
    final AppState st = AppState(isAr: false, webFonts: false);
    st.openProject(pr);
    final List<BeamRow> rows = beamRowsFromModel(
      st.model!,
      section: (BeamLine l) => const BeamSection(
        widthMm: 300,
        depthMm: 600,
        coverMm: 40,
        bottomBarMm: 16,
        bottomCount: 4,
        topBarMm: 16,
        topCount: 3,
        stirrupMm: 8,
        stirrupSpacingMm: 150,
        stirrupLegs: 2,
      ),
    );
    final BridgeResult b = const PlateBridge().beamSheet(
        project: referenceProject().name,rows: rows, sheetNo: 'S-08');
    final List<PlateView> views = b.plates.first.at(10).views;
    final PlateView table = views.firstWhere((PlateView v) => v.notToScale);
    final PlateView section = views.firstWhere((PlateView v) => !v.notToScale);
    final LayoutResult r = const LayoutEngine().compose(
      views: <PlateView>[table, section],
      paper: Paper(size: PaperSize.a2),
      block: TitleBlock(project: 'REFERENCE', title: 'MIXED', sheetNo: 'S-08'),
    );
    expect(r.refusals, isEmpty, reason: r.refusals.join('; '));
    expect(r.sheets, hasLength(1));
    final SheetLayout sh = r.sheets.first;
    // The table carries no scale, the section carries its own, and the block
    // does not put the table's page under a number that belongs to the section.
    expect(
      sh.views.where((PlacedView p) => p.view.notToScale),
      hasLength(1),
    );
    expect(sh.scaleLabel, isNot(contains('AS SHOWN')));
    expect(
      sh.scaleLabel,
      SheetScale.label(section.scaleDenominator),
      reason: 'the only scaled view on the sheet is the section, and the block '
          'prints its scale; the table says NOT TO SCALE under itself',
    );
    expect(sh.smallestPrintedTextMm, greaterThanOrEqualTo(kReadableMm - 1e-6));
  });

  // A plate that does not fit one sheet is split, not refused. A4 is the paper
  // an engineer with a small printer has, and S-08 - a table, one elevation and
  // two sections - does not fit it whole. The split composed the sheets and
  // then threw them away when the last group would not fit anywhere, and the
  // exporter reported "no single sheet size holds every plate of the set": two
  // sheets of work deleted by a return statement, and a message that says
  // nothing can be done when two thirds of it already was. This holds the
  // split, so restoring the single-sheet protection breaks it here instead of
  // on a site.
  test('A4 splits the beam plate into sheets instead of refusing it', () {
    final Project pr = _project();
    final AppState st = AppState(isAr: false, webFonts: false);
    st.openProject(pr);
    final List<BeamRow> rows = beamRowsFromModel(
      st.model!,
      section: (BeamLine l) => const BeamSection(
        widthMm: 300,
        depthMm: 600,
        coverMm: 40,
        bottomBarMm: 16,
        bottomCount: 4,
        topBarMm: 16,
        topCount: 3,
        stirrupMm: 8,
        stirrupSpacingMm: 150,
        stirrupLegs: 2,
      ),
    );
    final BridgeResult b = const PlateBridge().beamSheet(
        project: referenceProject().name,rows: rows, sheetNo: 'S-08');
    final ExportResult out = const PlateExporter().write(b.plates, size: PaperSize.a4);
    // The plate is either on the paper or the sheet says what is missing. What
    // it may never do is come back empty with "no single sheet size holds every
    // plate of the set": that sentence was printed for a plate whose sheets had
    // already been composed and then thrown away.
    // Two answers are honest on A4 and one is not. The set may come back with
    // sheets; or it may refuse by name, because the elevations of this building
    // need more paper than A4 has and a plate may not shrink below the scale it
    // declared. What it may never do is come back empty with the sentence this
    // test was written for - "no single sheet size holds every plate of the
    // set" - which named neither the drawing nor the paper nor the millimetres.
    if (out.sheets.isEmpty) {
      final String why = out.refusals.join(' ');
      expect(why, isNotEmpty,
          reason: 'an empty set with no reason is a plate he cannot print');
      expect(why, contains('S-08'));
      expect(why, matches(RegExp(r'\d+ mm')),
          reason: 'a refusal that does not say how many millimetres it needed '
              'cannot be acted on');
      return;
    }
    // Every sheet that came out prints its own scale, and none of them is the
    // 1:100 a greedy split reached for to fit two views on one page.
    for (final SheetLayout sh in out.sheets) {
      expect(sh.views, isNotEmpty);
      expect(sh.smallestPrintedTextMm, greaterThanOrEqualTo(kReadableMm - 1e-6));
    }
    // What did not fit is named, with a number and a way out - not "no single
    // sheet size holds every plate of the set".
    if (out.refusals.isNotEmpty) {
      final String why = out.refusals.first;
      expect(why, contains('S-08'));
      expect(why, contains('SECTION'));
      expect(why, matches(RegExp(r'\d+ mm')));
    }
  });
}

PaperSize _paperOf(String? code) {
  for (final PaperSize s in PaperSize.values) {
    if (s.code == code) return s;
  }
  return PaperSize.a1;

}
