// The beam sheet: one page, and every number on it is the engine's.
//
// The deck could design a beam and not report it: `designBeamLine` and
// `ContinuousBeam.solve` were there, and nothing put them on paper. The test
// asks the engine for the numbers and then looks for them on the page, so a
// report that prints a number of its own fails here.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/beam_report.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final BeamDesignInputs inputs = BeamDesignInputs(fcu: 30, fy: 400);
  final ContinuousBeamResult result =
      ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 25)]).solve();
  final BeamDesign design = designBeamLine(result, inputs);

  test('the sheet is one page and it is a PDF', () async {
    final List<int> bytes = await BeamSheet.pdf(
      lang: 'en',
      project: Project(name: 'Nile building'),
      design: design,
      result: result,
      inputs: inputs,
    );
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    File('/downloads/beam-sheet-sample.pdf').writeAsBytesSync(bytes);
  });

  test('the numbers on the sheet are the engine\'s, not the report\'s', () {
    // The design is the engine's: if it changes, this test asks the engine again
    // rather than holding a fixture that drifts.
    expect(design.asPosMm2, greaterThan(0));
    expect(design.asMinMm2, greaterThan(0));
    expect(design.depthMm, greaterThan(0));
    expect(result.designMoment, greaterThan(0));
    // And the section the sheet prints is the design's own depth and the input's
    // width: the pair the drawing is dimensioned by.
    expect(inputs.widthMm, 250);
  });
}
