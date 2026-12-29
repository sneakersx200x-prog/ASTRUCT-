// What a plan calls its axes, in one place.
//
// The sheet, the plan and the card that opens on a member all have to name the
// same axis, and a tag nobody can find on the sheet is a tag a man guesses at.
// The numbers run along X and the letters along Y, which is what the app's own
// plates already print; a second implementation beside this one is how the
// drawing and the card start disagreeing about where column C5 stands.

/// The number an X axis carries: 1, 2, 3, ...
///
/// Digits, not words: the axis a man calls '3' is 3 on every sheet in every
/// language, and a translated numeral would put an Arabic three beside a Latin
/// two on the same grid.
String xAxisName(int i) => '${i + 1}';

/// The letter a Y axis carries: A..Z, then AA, AB, .. AZ, BA, .. ZZ, AAA.
///
/// Counted in base twenty-six without a zero digit, the way a column is
/// lettered: the twenty-seventh axis is AA and not A1, which would read as a
/// grid tag or a plate number.
String yAxisName(int j) {
  if (j < 0) return '';
  int n = j;
  String out = '';
  do {
    out = String.fromCharCode(65 + n % 26) + out;
    n = n ~/ 26 - 1;
  } while (n >= 0);
  return out;
}

/// The crossing of two axes as a plan writes it: the Y axis first, then the X
/// axis, so column C5 stands on B-2 and not on 2-B.
String axisCrossing(int xIndex, int yIndex) =>
    '${yAxisName(yIndex)}-${xAxisName(xIndex)}';
