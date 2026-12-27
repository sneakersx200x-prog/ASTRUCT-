import '../../../report/doc_l10n.dart' show docTr;

// The one sentence about seismic actions, in a file with no Flutter import so
// the screens, the PDF sheets and the DXF drawings can all carry the same
// words. It was in the widget before this, which the drawings cannot import.
//
// The wording is about what reaches the app, not about what the clause asks:
// there is no seismic combination anywhere in the load chain, so a footing or a
// pile cap is not withholding a check, it has nothing to check against. When
// ECP 201 §8 is implemented, this file changes once and every surface follows.
/// The words are the same as [kSeismicNoteDxf] on purpose: one sentence, printed
/// on twelve sheets, so it is written once.
///
/// It names no chapter. The old wording said "ECP 201 chapter 8", and the two
/// sources disagree about the number - the seismic chapter of the concrete code
/// is 6 - so a clause reference that might be wrong is not printed on a drawing.
/// The sentence says what is true of this build: the module exists and is not
/// connected, so the vertical loads are all this design carries.
const String kSeismicNote =
    'This design carries the vertical loads alone because the seismic module is '
    'built but not yet connected to the calculation, so the seismic case has to '
    'be checked separately until it is.';

/// The same sentence for a drawing. It used to differ by one character, the
/// section sign; it is now the same words as [kSeismicNote] because that sign
/// failed in the app's own font too. It stays a separate constant so no drawing
/// restates the sentence itself.
const String kSeismicNoteDxf =
    'This design carries the vertical loads alone because the seismic module is '
    'built but not yet connected to the calculation, so the seismic case has to '
    'be checked separately until it is.';

/// The same sentence cut into drawing lines. A DXF text entity has one line, so
/// a long note has to be wrapped where it is printed, and the words still come
/// from [kSeismicNote] and nowhere else.
List<String> seismicNoteLines({int maxChars = 46, String lang = 'en'}) {
  // The sentence is a key: the drawing asks the dictionary for it in its own
  // language and wraps the answer. Wrapping the English and translating the
  // lines afterwards would cut the sentence where English wants the cut.
  final words = docTr(lang, kSeismicNoteDxf).split(' ');
  final lines = <String>[];
  var line = '';
  for (final w in words) {
    final next = line.isEmpty ? w : '$line $w';
    if (next.length > maxChars && line.isNotEmpty) {
      lines.add(line);
      line = w;
    } else {
      line = next;
    }
  }
  if (line.isNotEmpty) lines.add(line);
  return lines;
}
