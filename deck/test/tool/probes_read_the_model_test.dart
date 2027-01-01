// A measurement reads the bars the engine printed, and nothing else.
//
// The two probes that measure beams took the top count from the hogging area
// alone (`asNegMm2`), while the engine details the top face for
// `max(asNegMm2, asMinMm2)`: a face whose moment needs less than the minimum
// steel is still drawn at the minimum. On the reference building hogging
// governs on all seven beams (X1 651 against 315, Y2 1054 against 465), so the
// two numbers are equal there and the defect is dormant, not absent - which is
// why the case below is built with the minimum governing.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/screens/beams/beams_screen.dart' show beamLayoutsFor;
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/measure_plates.dart' show printedBarCounts;

void main() {
  test('every beam on the reference measures the bars the model prints', () {
    final app = AppState();
    app.openProject(referenceProject());
    final reading = app.reading()!;
    for (final b in reading.beams) {
      final d = b.design;
      final measured = printedBarCounts(
        asPosMm2: d.design.asPosMm2,
        asNegMm2: d.design.asNegMm2,
        asMinMm2: d.design.asMinMm2,
        bottomBarMm: d.inputs.bottomBarMm,
        topBarMm: d.inputs.topBarMm,
      );
      final model = beamLayoutsFor(
        widthMm: d.design.widthMm,
        coverMm: d.inputs.coverMm,
        stirrupMm: d.design.stirrupBarMm,
        aggregateMm: null,
        bottomBarMm: d.inputs.bottomBarMm,
        topBarMm: d.inputs.topBarMm,
        asPosMm2: d.design.asPosMm2,
        asNegMm2: d.design.asNegMm2,
        asMinMm2: d.design.asMinMm2,
      );
      expect(measured.top, model.top.count, reason: '${b.line.name}: top');
      expect(measured.bottom, model.bottom.count,
          reason: '${b.line.name}: bottom');
    }
  });

  test('a face the minimum governs is measured at the minimum, not at the '
      'hogging area', () {
    // The case the reference cannot produce: 100 mm2 of hogging steel wanted,
    // 400 mm2 required by the minimum.
    const double asNeg = 100, asMin = 400, bar = 12;
    final int measured = printedBarCounts(
      asPosMm2: 500,
      asNegMm2: asNeg,
      asMinMm2: asMin,
      bottomBarMm: bar,
      topBarMm: bar,
    ).top;
    final int model = beamLayoutsFor(
      widthMm: 250,
      coverMm: 50,
      stirrupMm: 8,
      aggregateMm: null,
      bottomBarMm: bar,
      topBarMm: bar,
      asPosMm2: 500,
      asNegMm2: asNeg,
      asMinMm2: asMin,
    ).top.count;
    expect(measured, model, reason: 'the probe and the model disagree');
    // And the old shape of the probe - the hogging area alone - reads a
    // different number here, which is the measurement error this guards.
    expect(barCountFor(asNeg, bar), isNot(measured));
  });
}
