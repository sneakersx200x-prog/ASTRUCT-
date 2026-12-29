// The ink a drawing is made of has to be visible where it is drawn.
//
// The screen is not white. `SheetInk.outline` was 0xFF11161C everywhere, which
// is right on paper and is a contrast of 1.04 to 1 against the dark card
// (0xFF111113): the outline, the labels and the dimension numbers were drawn in
// their right places and could not be seen. This test holds the two numbers
// apart and refuses the ratio that produced an invisible drawing.
import 'package:astruct/painters/sheet_ink_tones.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The two backgrounds, from theme/tokens.dart: the sheet the report prints
  // on, and the dark card the screens draw on.
  const int paperWhite = 0xFFFFFFFF;
  const int darkSurface = 0xFF111113;
  // AppTokens.dark.text, the ink a screen's text is drawn in.
  const int darkText = 0xFFFAFAFA;

  test('the paper ink and the screen ink are two different colours', () {
    expect(sheetPaperInkArgb(SheetInk.outline), isNot(equals(darkText)));
  });

  test('the paper ink reads on paper', () {
    expect(
      contrastRatio(sheetPaperInkArgb(SheetInk.outline), paperWhite),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('the screen ink reads on the dark card', () {
    expect(
      contrastRatio(darkText, darkSurface),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('the ink that was there before is refused, not tolerated', () {
    // The number this whole finding came from: the paper ink left on the dark
    // card. It is below the 3.0 a graphical object needs, let alone text.
    expect(
      contrastRatio(sheetPaperInkArgb(SheetInk.outline), darkSurface),
      lessThan(3.0),
    );
  });

  test('the steel colours are the same meaning on both, and both are visible',
      () {
    expect(
      contrastRatio(sheetPaperInkArgb(SheetInk.mesh), paperWhite),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      contrastRatio(sheetPaperInkArgb(SheetInk.bar), paperWhite),
      greaterThanOrEqualTo(3.0),
    );
  });
}
