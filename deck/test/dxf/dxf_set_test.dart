import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_set.dart';
import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_inputs.dart';

/// The DXF set: what a project can be drawn as, and what it cannot.
///
/// Two things are held here and not in the builders' own tests. The first is the
/// gate: a screen asks [DxfSet.readiness] before it offers the button, so a
/// button that is live over nothing, and a button that is dead over a slab the
/// project holds, are both defects this file fails on. The second is the file:
/// the drawing the set hands out is parsed back, because a sheet that opens in
/// AutoCAD with no entity in it is a file that costs a draughtsman a morning.
void main() {
  const SlabInputs inputs = SlabInputs(
    fcu: 30,
    fy: 400,
    cover: 25,
    barDiameter: 12,
    thickness: 180,
  );
  final PanelResult panel = designOneWayPanel(
    spanM: 4.0,
    otherSpanM: 8.0,
    wu: 12.5,
    fcu: inputs.fcu,
    fy: inputs.fy,
    thickness: inputs.thickness,
    cover: inputs.cover,
    barDiameter: inputs.barDiameter,
    continuity: 1,
  );
  final Project project = Project(name: 'Test building');
  final ReportInputs read = ReportInputs(slab: inputs, panel: panel);

  test('a project with a slab can be drawn, and the set says so', () {
    final DxfReadiness ready = DxfSet.readiness(read);
    expect(ready.canExport, isTrue);
    expect(ready.ready, <String>["slab"]);
    // The three the report cannot read are named, not dropped: a set that
    // leaves a module out silently reads as a set that has no such module.
    expect(ready.absent.keys, containsAll(<String>['beams', 'columns', 'footings']));
    expect(ready.absent.containsKey('slab'), isFalse);
    expect(ready.why, contains('does not read'));
  });

  test('a project with no slab draws nothing, and says which key is missing', () {
    final DxfReadiness ready = DxfSet.readiness(const ReportInputs());
    expect(ready.canExport, isFalse);
    expect(ready.ready, isEmpty);
    expect(ready.absent['slab'], isNotEmpty);
    expect(DxfSet.build(project: project, inputs: const ReportInputs()), isEmpty);
  });

  test('the Arabic set names the gap in Arabic, not in English', () {
    final DxfReadiness ready = DxfSet.readiness(const ReportInputs(), lang: 'ar');
    // A Latin sentence on an Arabic sheet is a defect the reader sees and the
    // build does not, so the reason is checked in the language it is printed in.
    expect(ready.absent['beams'], contains('مش بيقرا'));
    expect(ready.absent['slab'], 'لم يحسب');
  });

  test('the sheet the set hands out opens as a millimetre DXF', () {
    final List<DxfSheet> sheets = DxfSet.build(project: project, inputs: read);
    expect(sheets, hasLength(1));
    final DxfSheet sheet = sheets.single;
    expect(sheet.member, 'slab');
    expect(sheet.fileName, 'Solid slab panel - Test building.dxf');

    final String dxf = sheet.dxf;
    expect(RegExp(r'^\s*0\s*\nSECTION').hasMatch(dxf), isTrue);
    expect(dxf.trimRight().endsWith('EOF'), isTrue);
    expect(dxf.contains('\$INSUNITS'), isTrue);
    for (final String layer in <String>[
      SlabDxf.outline,
      SlabDxf.mainSteel,
      SlabDxf.topSteel,
      SlabDxf.dims,
      SlabDxf.notes,
      SlabDxf.title,
    ]) {
      expect(dxf.contains(layer), isTrue, reason: 'layer $layer is missing');
    }
    // The project's name is on the sheet: a drawing that cannot be told from
    // another project's is a drawing that gets built in the wrong place.
    expect(dxf.contains('Test building'), isTrue);
  });

  test('the plate carries the sheet number, the project and the scale it is drawn at',
      () {
    // A loose drawing is not a shop drawing: the plate is what a draughtsman
    // opens, and it has to say which sheet it is and at what ratio. The composer
    // refuses a title block whose scale is not the one its views are drawn at,
    // so the two numbers here are the same number.
    final List<DxfSheet> plates = DxfSet.plates(project: project, inputs: read);
    expect(plates, hasLength(1));
    final DxfSheet plate = plates.single;
    expect(plate.title, 'Slab plan');
    // The plate is refused on nothing: the register's scale, the composer's
    // frame and the drawing's own ratio are one number, and the list that would
    // say otherwise is empty.
    expect(plate.problems, isEmpty, reason: plate.problems.join(' · '));
    expect(plate.fileName, 'Slab plan - Test building.dxf');

    final String dxf = plate.dxf;
    expect(RegExp(r'^\s*0\s*\nSECTION').hasMatch(dxf), isTrue);
    expect(dxf.trimRight().endsWith('EOF'), isTrue);
    for (final String said in <String>['S-09', 'Test building', '1:20']) {
      expect(dxf.contains(said), isTrue, reason: '$said is not on the plate');
    }
    // The drawing is on the sheet, not only the frame around it.
    for (final String layer in <String>[
      SlabDxf.outline,
      SlabDxf.mainSteel,
      SlabDxf.dims,
    ]) {
      expect(dxf.contains(layer), isTrue, reason: 'layer $layer is missing');
    }
  });

  test('a project with no slab composes no plate', () {
    expect(DxfSet.plates(project: project, inputs: const ReportInputs()), isEmpty);
  });
}
