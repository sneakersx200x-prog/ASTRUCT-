// How a deck card writes a number, and what it writes when there is none.
//
// Latin digits with a Latin thousands separator, in both languages: the
// workbook and the code clauses are Latin, and a reader comparing the app to
// the sheet must not have to convert in their head.
//
// One formatter for every card, so two cards cannot print the same figure two
// ways - and one dash, so a card with no source is recognised at a glance.
String deckNum(num value, int decimals) {
  final String raw = value.abs().toStringAsFixed(decimals);
  final int dot = raw.indexOf('.');
  final String whole = dot < 0 ? raw : raw.substring(0, dot);
  final String frac = dot < 0 ? '' : raw.substring(dot);
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
    out.write(whole[i]);
  }
  final String sign = value < 0 ? '-' : '';
  return '$sign$out$frac';
}

/// What a card prints when no engine produced its number.
const String kDeckNoValue = '—';

/// A phrase that mixes digits, units and Arabic words, isolated so the bidi
/// algorithm cannot reorder it.
///
/// "15.0 × 12.0" beside an Arabic word came out as "12.0 × 15.0" on the card:
/// the two numbers and the multiplication sign are all neutral, so the run took
/// the paragraph's direction and turned over. A dimension read backwards is a
/// wrong dimension, so the phrase carries its own direction.
String ltr(String s) => '\u2066$s\u2069';
