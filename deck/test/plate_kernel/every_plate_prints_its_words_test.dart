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
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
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
    'model': <String, dynamic>{
      'xSpans': <double>[4, 4],
      'ySpans': <double>[5],
      'floors': 5,
      'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.15,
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
  void checkPlate(String sheetNo, List<BridgePlate> plates) {
    if (plates.isEmpty) return;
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
    checkPlate('S-08', const PlateBridge().beamSheet(rows: rows, sheetNo: 'S-08').plates);
  });

  test('the footing plate prints its words', () {
    final BridgeResult built = const PlateBridge().footingSheet(
      footings: footingInputsForModel(model, project, refusals: <String>[]),
      sheetNo: 'S-03a',
      project: project.name,
    );
    checkPlate('S-03a', built.plates);
  });

  test('the slab plates print their words', () {
    final List<BridgeResult> slabs = <BridgeResult>[
      for (final SlabRow row in slabRowsFromModel(model))
        const PlateBridge().slabPlate(row: row, sheetNo: 'S-09b'),
    ];
    for (final BridgeResult b in slabs) {
      checkPlate('S-09b', b.plates);
    }
  });

  test('the wall plate prints its words', () {
    final BridgeResult built = const PlateBridge().wallSheetFromProject(
      project: project,
      model: model,
      sheetNo: 'S-11',
    );
    checkPlate('S-11', built.plates);
  });

  // The root of the 0.25 mm beam detail: a view drawn at one scale and placed
  // at another prints its words at the ratio between them. Nothing is placed
  // at a denominator it was not built for - that is the invariant, and the
  // smallest-word check above is what a breach of it looks like on paper.
  test('no view is placed at a scale it was not drawn at', () {
    final List<BridgePlate> plates = <BridgePlate>[
      ...const PlateBridge().beamSheet(
        rows: beamRowsFromModel(model, section: (BeamLine l) => _section),
        sheetNo: 'S-08',
      ).plates,
      for (final SlabRow row in slabRowsFromModel(model))
        ...const PlateBridge().slabPlate(row: row, sheetNo: 'S-09b').plates,
    ];
    // The list only shrinks. A view drawn at one scale and placed at another
    // prints its words at a fraction of the size they were computed for, and
    // that is a plate nobody can read. The two that do it today are named in
    // the baseline beside this file; a third fails here, and one of the two
    // leaving the list has to leave the baseline in the same commit.
    final Set<String> offenders = <String>{};
    for (final BridgePlate plate in plates) {
      for (final double d in <double>[5, 10, 20, 50]) {
        for (final PlateView v in plate.at(d).views) {
          if (v.view.scaleDenominator == d) continue;
          offenders.add('${plate.block.sheetNo}\t${v.label}');
        }
      }
    }
    final File baseline = File('test/plate_kernel/placed_scale_baseline.tsv');
    final Set<String> known = <String>{
      for (final String line in baseline.readAsLinesSync())
        if (line.trim().isNotEmpty) line,
    };
    final List<String> added = offenders.difference(known).toList()..sort();
    final List<String> gone = known.difference(offenders).toList()..sort();
    expect(added, isEmpty,
        reason: 'a view placed at a scale it was not drawn at:\n'
            '${added.join('\n')}');
    expect(gone, isEmpty,
        reason: 'these no longer offend, so they leave the baseline in this '
            'commit:\n${gone.join('\n')}');
  });
}

PaperSize _paperOf(String? code) {
  for (final PaperSize s in PaperSize.values) {
    if (s.code == code) return s;
  }
  return PaperSize.a1;
}
