import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;

// S-01: the general notes of the set.
//
// A notes sheet is where a set says what is true of every member, so that no
// member's plate has to repeat it. It carries no scale and no drawing: a note
// sheet with a scale is a note sheet a reader looks for a drawing on.
//
// Every note is a dictionary key. None of them cites a clause: a clause number
// on a sheet is a promise that this set applied it, and a promise that no test
// holds is debt. The notes that do cite clauses live on the plates whose engine
// computed them, where a test can check the number beside the sentence.
class GeneralNotesDxf {
  const GeneralNotesDxf({
    this.projectName = '',
    this.date,
    this.language = SheetLanguage.english,
    this.revision = 'A',
    this.level,
  });

  final String projectName;
  final DateTime? date;
  final SheetLanguage language;
  final String revision;

  /// The level the set is drawn for, or null when the project states none. A
  /// level this build does not have is not printed and not guessed.
  final String? level;

  /// The width the notes are set in, in drawing units.
  static const double _width = 17000;

  static const String _layerTitle = 'title';
  static const String _layerText = 'text';

  /// The notes, in the order they print. Each is a key in the dictionary, so
  /// the sheet is in one language and the words live with the other words.
  static const List<String> notes = <String>[
    'All dimensions are in millimetres unless a plate states otherwise.',
    'The concrete grade and the steel grade of a member are the ones its own '
        'plate states; no member inherits a grade from this sheet.',
    'The cover of a member is the cover its own plate states, and it is '
        'measured to the outside of the outermost bar.',
    'Bar marks, diameters, lengths and bending dimensions are in the general '
        'bar schedule (S-12). A bar on a plate without a mark in that schedule '
        'is not to be cut.',
    'No bar is substituted for another diameter, and no bar is moved to make '
        'room for a service, without the designer saying so in writing.',
    'Laps are at the positions the member plate shows. A lap moved to avoid a '
        'congestion is a lap in a place nobody checked.',
    'Concrete is cured and props are struck as the specification states; this '
        'set does not state a curing period.',
    'This set is not for construction while the seismic case is not in the '
        'design: the vertical loads are designed, and the seismic case must be '
        'checked on its own.',
  ];

  DxfDocument build() {
    final doc = DxfDocument(title: 'General notes');
    doc
      ..layer(_layerTitle, 7, lineWeightMm: 0.25)
      ..layer(_layerText, 7, lineWeightMm: 0.18);

    var y = 0.0;
    doc.text(
      language.say('GENERAL NOTES'),
      x: language == SheetLanguage.arabic ? _width : 0,
      y: y,
      heightMm: 400,
      align: language == SheetLanguage.arabic
          ? DxfAlign.right
          : DxfAlign.left,
      layer: _layerTitle,
    );
    y -= 700;
    doc.line(0, y, _width, y, layer: _layerTitle);
    y -= 700;

    // An Arabic line extends to the left of where it is anchored, so the block
    // is anchored on the right margin and the number stands to the right of it:
    // a list whose numbers are on the left of Arabic sentences is a list read
    // from the wrong end.
    final arabic = language == SheetLanguage.arabic;
    for (var k = 0; k < notes.length; k++) {
      // The number and the sentence are two runs: a Latin figure and an Arabic
      // sentence in one run are reordered by the bidi pass, and a note whose
      // number lands at the end of the line is a note read out of order.
      doc.text(
        '${k + 1}.',
        x: arabic ? _width + 500 : 0,
        y: y,
        heightMm: 260,
        layer: _layerText,
        align: arabic ? DxfAlign.right : DxfAlign.left,
      );
      doc.text(
        language.say(notes[k]),
        x: arabic ? _width : 500,
        y: y,
        heightMm: 200,
        layer: _layerText,
        align: arabic ? DxfAlign.right : DxfAlign.left,
      );
      y -= 1000;
    }

    y -= 300;
    doc.text(
      language.say('Project: {0}', [projectName]),
      x: 0,
      y: y,
      heightMm: 220,
      layer: _layerTitle,
    );
    return doc;
  }
}
