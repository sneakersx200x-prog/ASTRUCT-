// A number as a field shows it.
//
// A double carries digits nobody entered: 1.44496908375492 is a ratio the
// engine divided, not a reading the engineer took. A field that prints it says
// the app is not finished, and a field too narrow for it clips the digits that
// matter. So every number that reaches a field goes through here: rounded to
// what the number means, never cut.
//
// The rule the pages follow:
//   · a whole number prints whole (250, not 250.0);
//   · a ratio prints to three places (1.445);
//   · a length, a load or a pressure prints to three places and loses the
//     trailing zeros that carry no information (3.5, not 3.500).
library;

/// A number as a field shows it: rounded to [places], trailing zeros dropped,
/// and the empty string for a value that is not a number at all.
///
/// Rounding, not cutting: a length that does not fit its field is shown to
/// three places and still adds up, where a cut number silently loses a digit
/// and reads as a smaller number than it is.
String fieldText(double? v, {int places = 3}) {
  if (v == null || v.isNaN || v.isInfinite) return '';
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toStringAsFixed(0);
  String s = v.toStringAsFixed(places);
  if (s.contains('.')) {
    while (s.endsWith('0')) {
      s = s.substring(0, s.length - 1);
    }
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  }
  return s;
}

/// A ratio as a field shows it: three places, the way the code prints one.
String ratioText(double? v) => fieldText(v, places: 3);

/// A reading as a page prints it: two places, for a number a man reads off a
/// page rather than types into a field.
String readingText(double? v) => fieldText(v, places: 2);
