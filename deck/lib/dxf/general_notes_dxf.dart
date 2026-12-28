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

  /// The notes in the plate's language.
  ///
  /// They are not drawn here. A note is text, and text is set at its own size on
  /// the paper: drawn inside the view, a longer note made the view taller, the
  /// composer fitted it smaller, and the notes printed the same size as before -
  /// the number moved and nothing changed. The plate's frame draws them at
  /// [SheetFrame]'s fixed note line, and the composer gives the drawing the
  /// room that is left.
  List<String> strings() => [for (final n in notes) language.say(n)];
}
