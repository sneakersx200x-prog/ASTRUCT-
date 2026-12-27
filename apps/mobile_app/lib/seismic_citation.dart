// Which book a clause number belongs to, written beside the number.
//
// Every number the seismic module prints is read from ECP 201, the loads code,
// chapter 8. The number alone does not say so, and the trap is real: 203, the
// concrete code, prints its chapter-6 clauses with the groups reversed, so its
// printed «8-6» is clause 6-8 - and a bare «8-6-3-2» reads as 203's, which is
// quality control of concrete, not structural regularity. 203's own 6-8-1 says
// the seismic forces are determined by code 201, so both readings are of a real
// book and only one of them is the clause that was applied.
//
// So the book travels with the number, in the language of the page. One helper,
// one wording: a screen cannot invent a third form, and a clause that is 203's
// says 203.

import 'l10n.dart';

/// The book, in the language of the page.
String seismicBookLabel(String book) => book == '203'
    ? (isArabic ? 'كود ٢٠٣' : 'ECP 203')
    : (isArabic ? 'كود ٢٠١' : 'ECP 201');

/// «8-6-3-2 (كود ٢٠١)» - a clause number that cannot be read as the other
/// book's. A table or a figure keeps its own name and still gets the book.
String seismicClauseLabel(String clause, {String book = '201'}) {
  final c = clause.trim();
  if (c.isEmpty) return '';
  return '$c (${seismicBookLabel(book)})';
}

/// «8-6-3-2 (كود ٢٠١) · p.129», or the clause alone when there is no page.
String seismicCitation(String clause, String page, {String book = '201'}) {
  final label = seismicClauseLabel(clause, book: book);
  final p = page.trim();
  if (label.isEmpty) return p;
  return p.isEmpty ? label : '$label · $p';
}
