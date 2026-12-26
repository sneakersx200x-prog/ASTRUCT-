// The one sentence about seismic actions, in a file with no Flutter import so
// the screens, the PDF sheets and the DXF drawings can all carry the same
// words. It was in the widget before this, which the drawings cannot import.
//
// The wording is about what reaches the app, not about what the clause asks:
// there is no seismic combination anywhere in the load chain, so a footing or a
// pile cap is not withholding a check, it has nothing to check against. When
// ECP 201 §8 is implemented, this file changes once and every surface follows.
/// The words are the same as [kSeismicNoteDxf] on purpose: the section sign
/// renders as «gB» in the app's own font stack, which was caught in a widget
/// render and would be caught by a man reading a code reference off the sheet.
/// A reference that reads as two letters is worse than one spelled out.
const String kSeismicNote =
    'The loads on this row are entered, and the seismic combination has not been '
    'applied to them: this design carries gravity and the other loads alone. The '
    'footings that come from the model do carry it - the base shear, the '
    'overturning moment and the 1.12 D + alpha L + S combination - but a row '
    'typed here is not one of them, so carry the seismic case in yourself or let '
    'the model produce the row.';

/// The same sentence for a drawing. It used to differ by one character, the
/// section sign; it is now the same words as [kSeismicNote] because that sign
/// failed in the app's own font too. It stays a separate constant so no drawing
/// restates the sentence itself.
const String kSeismicNoteDxf =
    'The loads on this row are entered, and the seismic combination has not been '
    'applied to them: this design carries gravity and the other loads alone. The '
    'footings that come from the model do carry it - the base shear, the '
    'overturning moment and the 1.12 D + alpha L + S combination - but a row '
    'typed here is not one of them, so carry the seismic case in yourself or let '
    'the model produce the row.';

/// The same sentence cut into drawing lines. A DXF text entity has one line, so
/// a long note has to be wrapped where it is printed, and the words still come
/// from [kSeismicNote] and nowhere else.
List<String> seismicNoteLines({int maxChars = 46}) {
  final words = kSeismicNoteDxf.split(' ');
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
