// The foundation plan as a PDF, written for a person to open.
//
// The page is PlatePage's: the same DxfDocument the DXF file is written from,
// drawn at the sheet's own paper size. This test exists because the fonts are
// read through rootBundle, and only a Flutter runtime can do that.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/foundation_plan_dxf.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/report/plate_page.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const FootingsConfig config = FootingsConfig(
    qAllow: 250,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.4,
    soilDensity: 18,
    concreteDensity: 25,
  );

  test('the foundation plan, as a PDF', () async {
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
    );
    final design = footingsForModel(
      m,
      lateralCases: const [],
      config: config,
      columnsConfig: columnsConfigOf(
      model: m,
      project: m.inputs?.project,
      fcu: config.fcu,
      fy: config.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    final placed = footingsOnModel(m, design);
    final plan = FoundationPlanDxf(
      model: m,
      pads: placed.pads,
      unplaced: placed.unplaced,
      projectName: 'عمارة سكنية · 5 أدوار',
      date: DateTime(2026, 12, 29),
      language: SheetLanguage.english,
      foundationLevelMm: -(config.foundingDepth ?? 0) * 1000,
    );
    final view = plan.build();
    final List<String> notes = <String>[
      'All levels in mm.',
      'Pads are tagged to the schedule; a pad without a row is poured from memory.',
    ];
    final SheetPaper paper = SheetComposer.paperFor(view, notes: notes);
    final SheetComposer probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'FOUNDATION PLAN',
        number: 'S-01',
        scale: 'as noted',
        project: 'Building A',
        date: DateTime(2026, 12, 29),
      ),
    );
    final SheetScale? scale = probe.scaleFor(view);
    if (scale == null) {
      throw StateError('the plan fits no standard scale');
    }
    final SheetComposer composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'FOUNDATION PLAN',
        number: 'S-01',
        scale: scale.label,
        project: 'Building A',
        date: DateTime(2026, 12, 29),
        level: 'Foundation',
        notes: notes,
        unitsPerMm: scale.denominator,
      ),
    )..place(view, label: 'Foundation plan', scale: scale);
    final doc = composer.build();
    // ignore: avoid_print
    print('PLATE entities=${doc.entities.length} '
        'paper=${doc.paperWidthMm}x${doc.paperHeightMm}');
    final bytes = await PlatePage.pdf(doc);
    final File out = File('build/plate.pdf');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('PLATE bytes=${bytes.length} path=${out.absolute.path}');
    expect(bytes.length, greaterThan(1000));
  });
}
