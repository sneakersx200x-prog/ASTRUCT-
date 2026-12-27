// The guards are tested where they bite: the sheet and the drawing.
//
// An area that came out infinite used to be printed as a number and drawn at a
// spacing derived from it ("Ø10 @ 0 mm"), and the DXF drew a bar every zero
// millimetres. A guard nobody tests is a promise, so these build the real
// report and the real document from a panel that cannot be designed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/slab_report.dart';

PanelResult _uncomputable() => PanelResult(
      spanM: 5.0,
      ratio: 1.0,
      applicable: true,
      note: '',
      mPos: 400,
      mNeg: 400,
      asPos: double.infinity,
      asNeg: double.infinity,
      asMinPerMetreMm2: 240,
      muLim: 84.6,
      q: 0.32,
      qcu: 0.72,
      minThickness: const SlabMinThickness(
        requiredMm: 125,
        ratioMm: 125,
        absoluteMm: 80,
        twoWay: false,
        continuity: 1,
      ),
      thickness: 140,
    );

PanelResult _designable() => PanelResult(
      spanM: 5.0,
      ratio: 1.0,
      applicable: true,
      note: '',
      mPos: 40,
      mNeg: 30,
      asPos: 400,
      asNeg: 300,
      asMinPerMetreMm2: 240,
      muLim: 84.6,
      q: 0.32,
      qcu: 0.72,
      minThickness: const SlabMinThickness(
        requiredMm: 125,
        ratioMm: 125,
        absoluteMm: 80,
        twoWay: false,
        continuity: 1,
      ),
      thickness: 140,
    );

const _inputs = SlabInputs(
  fcu: 30,
  fy: 400,
  cover: 20,
  barDiameter: 10,
  thickness: 140,
);

SlabReport _report(PanelResult panel) => SlabReport(
      lang: 'en',
      project: Project(name: 'guard test'),
      inputs: _inputs,
      panel: panel,
    );

void main() {
  test('the sheet is one section with no numbers when the area is infinite',
      () {
    final sections = _report(_uncomputable()).sections;
    expect(sections.length, 1);
    expect(sections.single.rows.length, 1);
    expect(sections.single.rows.single.value, 'not computable');
  });

  test('a designable panel still prints its whole sheet', () {
    final sections = _report(_designable()).sections;
    expect(sections.length, greaterThan(3));
    expect(sections.any((s) => s.heading == 'Flexure'), isTrue);
  });

  test('the drawing carries no bars when the area is infinite', () {
    final doc = SlabDxf.document(
      project: Project(name: 'guard test'),
      inputs: _inputs,
      panel: _uncomputable(),
    );
    expect(doc.entities.whereType<DxfCircle>(), isEmpty);
  });

  test('a designable panel draws its bars', () {
    final doc = SlabDxf.document(
      project: Project(name: 'guard test'),
      inputs: _inputs,
      panel: _designable(),
    );
    expect(doc.entities.whereType<DxfCircle>(), isNotEmpty);
  });
}
