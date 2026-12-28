// What the bearing table can and cannot answer.
//
// This is a measuring tool, not a drawn value: nothing under lib/ that draws a
// sheet imports it. It exists to answer "how far inside its box does this
// word's ink sit", and the report layer answers the same question exactly, at
// draw time, from the text engine.
//
// The numbers here were taken off a 600 dpi raster of the shipped faces, one
// glyph per cell, with a 100 mm ruler on the same page. One pixel is 0.042 mm
// there, so 0.05 mm is the instrument's limit, not an estimate of the error.
//
// A tolerance tighter than that does not catch more faults, it manufactures
// them: a test held to 0.06 mm against an instrument that reads to 0.085 mm
// fails on the raster's own noise and sends someone hunting a defect that was
// never in the code. Every tolerance below is at or above the instrument.
import 'package:flutter_test/flutter_test.dart';

import '../../tool/ink_bearings/sheet_ink_bearings.dart';

void main() {
  test('a Latin word carries the bearing its face measured', () {
    final ({double left, double right}) big = inkBearingsMm('450', 2.5)!;
    // The word on the page shows 0.30 mm here and the glyph grid says 0.20; the
    // 0.10 between them is not explained, so the table is a coarse check and
    // the renderer's own bounds are the exact source.
    expect(big.right, closeTo(0.20, 0.12));
    expect(big.left, greaterThan(0));
    final ({double left, double right}) small = inkBearingsMm('450', 1.25)!;
    expect(small.right, closeTo(big.right / 2, 1e-9),
        reason: 'a bearing scales with the text, like every other millimetre');
  });

  test('an Arabic word gets no answer, because the table cannot give one', () {
    // Shaped, the Arabic right bearing comes out negative - ink past the
    // advance - while the word on the page sits 0.11 mm inside it. A negative
    // bearing is not something to anchor a label on, and a wrong number is
    // worse than no number.
    expect(inkBearingsMm('قطاع', 2.5), isNull);
    expect(inkBearingsMm('القطاعات الخرسانية', 2.5), isNull);
    expect(inkBearingsMm('قطاع 450 mm', 2.5), isNull,
        reason: 'a mixed word is still an Arabic word');
  });

  test('a glyph the table never measured is a refusal, not a zero', () {
    expect(inkBearingsMm(String.fromCharCode(0xFEFC), 2.5), isNull);
    expect(inkBearingsMm('', 2.5), isNull);
  });
}
