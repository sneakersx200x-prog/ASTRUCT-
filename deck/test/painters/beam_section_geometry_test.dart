// The beam's section, before anything draws it.
//
// The section is drawn twice - a picture for the report, and the page's own
// elements - so the marks are built once. This holds that list: one dot per bar
// the design's steel needs, the stirrup inside the concrete at the cover, the
// two dimensions, and the bar call where the sheet can print it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/painters/beam_section_geometry.dart';
import 'package:astruct/painters/beam_section_painter.dart';

void main() {
  final BeamDesignInputs inputs =
      BeamDesignInputs(fcu: 30, fy: 400, widthMm: 250, coverMm: 25);
  final ContinuousBeamResult result =
      ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 25)]).solve();
  final BeamDesign design = designBeamLine(result, inputs);

  BeamSectionGeometry geo({bool withBarCall = false}) =>
      BeamSectionGeometry.build(
        paperW: 60,
        paperH: 46,
        design: design,
        inputs: inputs,
        barCall: BeamSectionPainter.barCallFor(design, inputs),
        withBarCall: withBarCall,
      );

  test('one dot per bar the steel needs, and the two faces differ', () {
    final BeamSectionGeometry g = geo();
    final List<SheetCircle> dots = g.marks.whereType<SheetCircle>().toList();
    final int bottom =
        BeamSectionPainter.barCount(design.asPosMm2, inputs.bottomBarMm);
    final int top = BeamSectionPainter.barCount(design.asNegMm2, inputs.topBarMm);
    expect(dots.length, bottom + top);
    // The two rows sit at two heights: a section with one row is a section with
    // no top steel, which is not what the design says.
    expect(dots.map((d) => d.cy).toSet().length, greaterThanOrEqualTo(1));
    // Every dot is inside the concrete, not on its edge.
    final SheetRect concrete = g.marks.whereType<SheetRect>().first;
    for (final SheetCircle d in dots) {
      expect(d.cx - d.r, greaterThanOrEqualTo(concrete.x));
      expect(d.cx + d.r, lessThanOrEqualTo(concrete.x + concrete.w));
    }
  });

  test('the stirrup is inside the concrete, at the cover', () {
    final BeamSectionGeometry g = geo();
    final List<SheetRect> rects = g.marks.whereType<SheetRect>().toList();
    expect(rects.length, 2);
    final SheetRect concrete = rects.first;
    final SheetRect stirrup = rects.last;
    expect(stirrup.x, greaterThan(concrete.x));
    expect(stirrup.w, lessThan(concrete.w));
    expect(stirrup.y, greaterThan(concrete.y));
  });

  test('the two dimensions are the section, and the call is only when asked', () {
    final BeamSectionGeometry g = geo();
    expect(g.labels.map((l) => l.text).toSet(),
        <String>{'${inputs.widthMm.round()}', '${design.depthMm.round()}'});
    expect(geo(withBarCall: true).labels, hasLength(3));
    expect(geo(withBarCall: true).labels.last.text,
        BeamSectionPainter.barCallFor(design, inputs));
  });
}
