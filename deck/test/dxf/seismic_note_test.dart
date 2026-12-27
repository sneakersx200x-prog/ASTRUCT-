import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_note_text.dart';

// The seismic sentence is printed on every sheet in the set, so a fault in it is
// printed twelve times. This holds it to the three things main asked for: it is
// one wording, it reads in one pass, and it names no clause it cannot stand
// behind.
void main() {
  test('one wording, for the screen and for the sheet', () {
    expect(kSeismicNote, kSeismicNoteDxf);
  });

  test('it reads in one pass', () {
    final note = kSeismicNote;
    expect(note.endsWith('.'), isTrue, reason: note);
    expect(note.contains(';'), isFalse, reason: 'a note with a semicolon is two notes: $note');
    expect(
      '.'.allMatches(note).length,
      1,
      reason: 'one sentence, one full stop: $note',
    );
    // A sentence that has to be read twice is the fault this replaces.
    expect(note.split(' ').length, lessThan(45), reason: note);
  });

  test('it names no chapter, because the number is not settled', () {
    expect(kSeismicNote.toLowerCase().contains('chapter'), isFalse);
    expect(kSeismicNote.contains('ECP'), isFalse);
    expect(kSeismicNote.toLowerCase().contains('clause'), isFalse);
  });

  test('the wrapped lines are the same sentence and nothing else', () {
    final joined = seismicNoteLines().join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    expect(joined, kSeismicNote);
    for (final line in seismicNoteLines()) {
      expect(line.length, lessThanOrEqualTo(46), reason: line);
    }
  });
}
