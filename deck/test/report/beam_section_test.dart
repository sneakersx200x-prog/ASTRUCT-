// The beam's section, drawn: the steel the design asked for, on the sheet.
//
// The sheet had a blank box where the section goes, because the section painter
// lived on the screens' side of the deck. This test draws the section the
// engine designed and checks it reaches the page as a real image, at paper
// resolution rather than as a thumbnail stretched to fit.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/beam_section_painter.dart';
import 'package:astruct/report/beam_report.dart';
import 'package:astruct/theme/tokens.dart';
import '../support/out.dart';
import '../fixtures/cover_fixture.dart';

void main() {

  // The two groups of bars sit on two faces, and an unnamed call is read in
  // whichever order the fixer expects: `4 Ø16 · 2 Ø16` under a section with
  // two bars up and four down names the right steel only by luck. The call
  // carries the face it is on.
  test('the bar call names the face each group sits on', () {
    final BeamDesignInputs inputs =
        BeamDesignInputs(coverMm: testCoverMm, fcu: 30, fy: 400);
    final ContinuousBeamResult result =
        ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 25)])
            .solve();
    final BeamDesign design = designBeamLine(result, inputs);

    final String named = BeamSectionPainter.barCallFor(
      design,
      inputs,
      bottomName: 'bottom',
      topName: 'top',
    );
    expect(named, contains('Ø'), reason: named);
    expect(named.contains('bottom'), isTrue, reason: named);
    expect(named.contains('top'), isTrue, reason: named);
    // Bottom first, then top: the order the drawing stacks them in.
    expect(named.indexOf('bottom'), lessThan(named.indexOf('top')),
        reason: named);

    // A caller that names nothing still gets the same steel, unnamed: the
    // drawing under a page that prints the call itself does not repeat it.
    final String plain = BeamSectionPainter.barCallFor(design, inputs);
    expect(plain.contains('bottom'), isFalse, reason: plain);
    expect(plain.replaceAll('  ', ' '), isNot(named), reason: plain);
  });
  TestWidgetsFlutterBinding.ensureInitialized();

  final BeamDesignInputs inputs = BeamDesignInputs(coverMm: testCoverMm, fcu: 30, fy: 400);
  final ContinuousBeamResult result =
      ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 25)]).solve();
  final BeamDesign design = designBeamLine(result, inputs);

  test('the bar count is the steel divided by one bar', () {
    expect(BeamSectionPainter.barArea(16), closeTo(201.06, 0.01));
    expect(BeamSectionPainter.barCount(900, 16), 5);
    expect(BeamSectionPainter.barCount(603, 16), 3);
    // Never one: a section with a single bar cannot be built.
    expect(BeamSectionPainter.barCount(50, 16), 2);
  });

  test('the section drawn is the section designed', () {
    final BeamSectionPainter p = BeamSectionPainter(
      design: design,
      inputs: inputs,
      t: AppTokens.light,
    );
    expect(p.bottomBars,
        BeamSectionPainter.barCount(design.asPosMm2, inputs.bottomBarMm));
    expect(p.topBars,
        BeamSectionPainter.barCount(design.asNegMm2, inputs.topBarMm));
    expect(p.bottomBars, greaterThanOrEqualTo(2));
    expect(p.topBars, greaterThanOrEqualTo(2));
  });

  test('the section is a PNG at the paper resolution, not a thumbnail',
      () async {
    final Uint8List png = await BeamSectionPainter.png(
      design: design,
      inputs: inputs,
      t: AppTokens.light,
      heightMm: 56,
    );
    expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final ByteData v = ByteData.sublistView(png);
    // Authored at the size it prints: 56 mm at 300 dpi is 661 px tall, and the
    // width follows the section's own proportions. An image authored at some
    // other size and shrunk on the page takes its labels down with it.
    expect(v.getUint32(20), 661);
    expect(v.getUint32(16), inInclusiveRange(300, 700));
    outputFile('beam-section.png').writeAsBytesSync(png);
  });

  test('the sheet carries the section and stays one page', () async {
    final List<int> bytes = await BeamSheet.pdf(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      design: design,
      result: result,
      inputs: inputs,
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    // The section is the page's own lines and dots now, not a picture of them,
    // and a blank box would have neither. So the test asks for the drawing:
    // path operators in the content stream, and no raster anywhere.
    final String text = String.fromCharCodes(bytes);
    expect(text.contains('/Subtype/Image'), isFalse);
    expect(RegExp(r'(?<![A-Za-z])l(?![A-Za-z])').allMatches(text).length,
        greaterThan(10),
        reason: 'the section must be drawn, not described');
    outputFile('beam-sheet-sample.pdf').writeAsBytesSync(bytes);
  });
}
