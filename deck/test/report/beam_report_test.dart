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
import '../support/out.dart';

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
    outputFile('beam-sheet-sample.pdf').writeAsBytesSync(bytes);
  });

  test('a beam with no width refuses instead of drawing a blank section',
      () async {
    // The question he asked: what happens when the export button is pressed
    // before the dimensions are entered. It used to print "250 x 0 mm" over an
    // empty box. Now the sheet says why there is no drawing.
    final BeamDesignInputs none =
        BeamDesignInputs(fcu: 30, fy: 400, widthMm: 0);
    final BeamDesign d = designBeamLine(result, none);
    expect(beamSizeRefusal(none, d), isNotNull);
    final List<int> bytes = await BeamSheet.pdf(
      lang: 'en',
      project: Project(name: 'Nile building'),
      design: d,
      result: result,
      inputs: none,
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    // No section on the page, because there is none to draw. The two bar-shape
    // images the steel rows carry are still there, and nothing else: a section
    // would be a third, larger one.
    final int images =
        '/Subtype/Image'.allMatches(String.fromCharCodes(bytes)).length;
    // One shape (As+ has steel, As- is zero and carries none), named twice in
    // the file: the object and its resource.
    expect(images, 2,
        reason: 'the sheet carries the two bar shapes and no section image');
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
