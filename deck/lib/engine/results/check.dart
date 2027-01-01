// One check, in the one shape every screen reads.
//
// Seventeen element families return their own result types, and fifty-odd files
// build their own rows. A screen that shows a check should not have to know
// which family produced it: it needs the number, what the number was held to,
// the two as a ratio, the verdict, and a sentence when there is one. That is
// this type, and a family converts to it rather than inventing a sixth shape.
//
// The verdict is not a boolean. "No" is seven different answers, and a reader
// takes a red mark as a verdict on his element: a check that could not be
// computed because an input is missing is not a failure, and a clause the engine
// never applies is the app's gap rather than the code's silence.
import '../../l10n/l10n.dart';
import '../../report/doc_l10n.dart' show docTrf;
import '../input/text/language.dart';
import 'source_ref.dart';

/// How a check came out. Seven states, because "no" is seven different answers.
enum CheckVerdict {
  /// Compared against its limit and inside it.
  pass('PASS', 'عدى'),

  /// Compared against its limit and outside it. The only state that is a
  /// verdict on the element itself.
  fail('FAIL', 'فشل'),

  /// Not compared: an input the comparison needs is not held, so nothing was
  /// computed. Not a failure, and never a pass.
  notComputed('NOT COMPUTED', 'مش محسوب'),

  /// Computed, with a question the engineer has to answer before it counts.
  review('REVIEW', 'مراجعة'),

  /// The code has no requirement for this element at all.
  silent('CODE SILENT', 'الكود ساكت'),

  /// A clause exists and the engine does not apply it. The app's gap, not the
  /// code's, and the row names the clause it is missing.
  notChecked('NOT CHECKED BY THE ENGINE', 'المحرك مابيفحصه'),

  /// The check does not apply to this design: the condition it tests is not
  /// present. Not a pass, and not a gap either.
  notApplicable('NOT APPLICABLE', 'مش منطبق');

  const CheckVerdict(this.en, this.ar);

  final String en, ar;

  String label() => currentLanguage == 'ar' ? ar : en;

  /// True only for the state that says the element itself is over a limit.
  bool get isFailure => this == fail;

  /// The one glyph a row carries for this state.
  ///
  /// Seven states need seven shapes: a screen that shows a green dot and a red
  /// dot tells the engineer only two things, and "the code is silent" and "the
  /// engine does not check it" are different facts that both end up looking
  /// like a colour. Each of these is distinct at a glance and none is a letter,
  /// so a row's state survives a black-and-white print.
  String get mark {
    switch (this) {
      case CheckVerdict.pass:
        return '\u2713'; // check
      case CheckVerdict.fail:
        return '\u2715'; // cross
      case CheckVerdict.notComputed:
        return '\u2014'; // em dash: nothing was computed
      case CheckVerdict.review:
        return '\u003F'; // question mark
      case CheckVerdict.silent:
        return '\u2205'; // empty set: the code has nothing
      case CheckVerdict.notChecked:
        return '\u2298'; // circled slash: the engine does not apply it
      case CheckVerdict.notApplicable:
        return '\u00B7'; // middle dot: not this element
    }
  }
}

/// How the number was verified, which is not one question but three: a number
/// the app worked out is verified by calculation, one held to a printed clause
/// is verified by the code, and one that comes back from a cube or a core is
/// verified by the laboratory. He has asked for the difference since the first
/// day, so every row says which one it is in a word.
enum CheckEvidence {
  code('CODE', 'كود'),
  calculation('CALCULATION', 'حساب'),
  laboratory('LABORATORY', 'معمل');

  const CheckEvidence(this.en, this.ar);

  final String en, ar;

  String label() => currentLanguage == 'ar' ? ar : en;
}

/// The verdict a comparison of two numbers gets, in one place.
///
/// Every element's checks make the same judgement on a value against a limit,
/// and each engine used to write it out: one compared with a bare `<=`, another
/// called anything near the limit a pass, a third said "review" at its own
/// threshold. Three elements, three answers to one question.
///
/// A value between [reviewFrom] of the limit and the limit itself is REVIEW, not
/// PASS: the column's 10.5 against a limit of 10 is a question for the engineer,
/// and so is 9.6 against 10 - the margin is what he is being shown, and a row
/// that says "passed" over a two per cent margin is a row that hides it.
///
/// [atMost] is the direction: a moment or a shear is held to a ceiling, and a
/// capacity is held to a floor. Passing the wrong one turns every row green.
CheckVerdict verdictAgainst({
  required double? value,
  required double? limit,
  bool atMost = true,
  double reviewFrom = 0.95,
  bool overIsReview = false,
}) {
  if (value == null || limit == null) return CheckVerdict.notComputed;
  // A floor against a measured length: nothing can be at least 16 mm apart at
  // -2.8 mm. The ratio below divides the limit by the value, and a negative
  // value gave a negative ratio - under 0.95, so the row came out a PASS. The
  // card printed "pass" beside a gap of minus three millimetres and the
  // drawing showed bars on top of one another.
  if (!atMost && value <= 0) return CheckVerdict.fail;
  final double ratio = atMost
      ? (limit == 0 ? (value == 0 ? 0 : 2) : value / limit)
      : (value == 0 ? 0 : limit / value);
  // Some limits are not pass-or-fail. Slenderness past the table's limit does
  // not fail the column: the clause raises the minimum steel by Eq 6-48 or 6-49
  // and the column takes an additional moment, so the answer is a question for
  // the engineer. Those rows say so, by name, where the rule is applied.
  if (ratio > 1 + 1e-9) {
    return overIsReview ? CheckVerdict.review : CheckVerdict.fail;
  }
  // Exactly at the limit is INSIDE the rule, and it is a pass, not a review.
  // A clause that says «لا يزيد عن» or «لا يقل عن» includes the equal value, so
  // a design computed on the limit is compliant - and a review means the number
  // needs an engineer's judgement, which a compliant number does not.
  //
  // The band below it still asks for a look: a value within 5 % of its limit is
  // worth reading twice. Keeping the two apart is the point - amber that lights
  // up on every design drawn at the limit stops meaning anything, and then it
  // cannot warn about the one that really needs a second look.
  //
  // The tolerance is the same 1e-9 the failure above uses, because a value that
  // is equal on paper can arrive as 1.0000000001 of its limit in floating
  // point: the equality has to be read the way the arithmetic reads it.
  if ((ratio - 1).abs() <= 1e-9) return CheckVerdict.pass;
  if (ratio >= reviewFrom) return CheckVerdict.review;
  return CheckVerdict.pass;
}

/// The sentence a row prints when its note has no translation.
///
/// A key, not a sentence: the row resolves it in the page's language like every
/// other sentence on the row. The report dictionary holds its Arabic.
const String kNoteNotTranslated = 'this row has no translated note';

/// One check, as the element's own engine made it.
class Check {
  const Check({
    required this.nameKey,
    required this.verdict,
    required this.source,
    this.value,
    this.limit,
    this.requirement,
    this.provided,
    this.noteEn = '',
    this.noteAr = '',
    this.noteKey = '',
    this.noteArgs = const <String>[],
    this.evidence = CheckEvidence.calculation,
    this.atMost = false,
    this.qualitative = false,
    this.unit = '',
    this.valueUnit,
    this.limitUnit,
    required this.id,
    this.elementId = '',
    this.fillInEn = '',
    this.fillInAr = '',
    this.needsInput = '',
    this.valueText = '',
    this.limitText = '',
    this.otherElement = false,
    this.assumptionsEn = const <String>[],
    this.assumptionsAr = const <String>[],
  }) : assert(
          verdict != CheckVerdict.silent || qualitative,
          'a row that says nothing is a value, not a check: a check with no '
          'verdict is a broken check or a missing input, and both have to say '
          'so. Mark the row qualitative, or give it a verdict.',
        );

  /// True when this row is a condition on ANOTHER element - a tie beam between
  /// two walls, a dowel in a pad - and not a check of the element whose card it
  /// sits on.
  ///
  /// A row like that may not set the element's state: a wall whose own rows all
  /// pass is a wall that passes, and a missing tie-beam field is a second thing
  /// the reader is told about, not a verdict on the wall. The row still prints,
  /// in its own card, because the field it waits for is real.
  final bool otherElement;

  /// The English text is the key: one string, looked up in the dictionary when a
  /// screen draws it. An engine does not hold a language.
  final String nameKey;

  /// This project's number. Null when the check was not computed, which is the
  /// honest state and not a zero: a zero would compare as a number.
  final double? value;

  /// The limit it was compared with, in [unit]. Null where the check has no
  /// numeric limit to state.
  ///
  /// `value` and `limit` are the old pair, and they carry two conventions in the
  /// same column: one row puts the capacity in `value` and the demand in `limit`,
  /// the next does the opposite. A reader cannot tell which without knowing the
  /// row. [provided] and [requirement] name the two numbers instead of their
  /// positions, and every row that fills them reads the same way: provided over
  /// requirement, and one or more is met.
  final double? limit;

  /// What the section provides, and what the clause asks for. Filled together or
  /// not at all: a row with one and not the other has no ratio, and says so
  /// rather than comparing a number with its own position in the row.
  final double? provided;
  final double? requirement;

  final String unit;

  /// The unit of each cell, where the two are not the same one. Null means the
  /// cell is in [unit]: a row comparing a moment with a moment says it once, and
  /// a row comparing a shear in kN with a capacity in kNm has to say it twice or
  /// the comparison is between two different things.
  final String? valueUnit;
  final String? limitUnit;

  /// The unit the value is in, and the unit the limit is in.
  String get valueUnitText => valueUnit ?? unit;
  String get limitUnitText => limitUnit ?? unit;

  /// True when both cells are stated in one unit, which is the only case in
  /// which their ratio means anything.
  bool get unitsAgree => valueUnitText == limitUnitText;

  /// True when the row states no unit at all for a cell it fills: the row can
  /// still be read, but a comparison in it cannot be checked against anything.
  bool get unitsUndeclared =>
      (value != null && valueUnitText.isEmpty) ||
      (limit != null && limitUnitText.isEmpty);

  /// A stable key for this row inside its element: what a screen, a test and
  /// the spec all name the same row by, so a row can be followed when its
  /// wording changes. It is a key and not a cell, and no screen prints it.
  final String id;

  /// The element family the row belongs to. A screen already is that element,
  /// so this is not printed either; it is what groups rows and what a lookup
  /// of the fill-in line keys on.
  final String elementId;

  /// What would make this row computable, when the engine cannot compute it: a
  /// field the element does not hold, or a value the project has not entered.
  /// The row stays not computed and says what it waits on, rather than a blank.
  final String fillInEn, fillInAr;

  /// The input this row is waiting for, as an id the required-inputs card knows
  /// how to place: `seismic.horizontalLoad`, `beam.supportWidth`. Empty on a
  /// row that is not waiting on an input.
  ///
  /// The note already says what is missing, in prose, and a screen cannot turn
  /// prose into a door. This is the same fact in a form the card can count,
  /// sort and open, and it is set where the row is made, so the sentence and
  /// the door cannot drift apart.
  final String needsInput;

  /// A cell that holds words instead of a number: the name of the method that
  /// governs, a condition on a stated input, or the word that says the check
  /// does not apply here. When it is filled it is what the cell prints, and
  /// [value] stays the number the arithmetic used.
  final String valueText;

  /// The same for the limit's cell: a limit the clause states in words rather
  /// than as a number, such as the item of a table.
  final String limitText;

  final CheckVerdict verdict;

  /// The clause and the printed page, or the word that says there is none.
  final SourceRef source;

  final String noteEn, noteAr;

  /// The note as a dictionary key with slots, resolved when it is printed.
  ///
  /// `noteEn` and `noteAr` are two sentences the engine wrote, which is two
  /// chances to say the same thing differently - and the Arabic one is a
  /// sentence the engine had to hold in a language it does not have. A key is
  /// one sentence: the English text is the key, the slots carry the numbers,
  /// and the sheet and the screen resolve the same key, so they cannot
  /// disagree.
  final String noteKey;
  final List<String> noteArgs;

  /// The assumptions the number rests on, one per line, behind a disclosure:
  /// a row that printed seven of them opened on a paragraph instead of on its
  /// number, and the line that says what is missing sat under all of it.
  ///
  /// Both languages are carried, as [noteEn] and [noteAr] are, so the screen
  /// prints the page's own without rebuilding the sentence.
  final List<String> assumptionsEn, assumptionsAr;

  /// The assumptions in the page's language, with the same fallback a note has.
  List<String> get assumptions {
    if (currentLanguage == 'ar') {
      return assumptionsAr.isNotEmpty ? assumptionsAr : assumptionsEn;
    }
    return assumptionsEn.isNotEmpty ? assumptionsEn : assumptionsAr;
  }

  bool get hasAssumptions => assumptions.isNotEmpty;

  final CheckEvidence evidence;

  /// True where the clause puts a ceiling on the value rather than a floor: a
  /// stirrup spacing is a ceiling, and a bar drawn from value/limit would read
  /// backwards for it - 200 mm against a 75 mm floor is not 267 % of a limit.
  final bool atMost;

  /// True where the two cells hold the things compared in words rather than two
  /// numbers under one rule: a band with a floor and a ceiling, or a condition
  /// on a stated input. There is no ratio for it, and no numeric agreement to
  /// test - the cells are still both filled.
  final bool qualitative;

  /// The row's name in the page's language. The key is the English text, so an
  /// English page prints the key and an Arabic one the dictionary's line:
  /// `arOf` alone printed Arabic on every page, which is the defect this one
  /// line was.
  String name() => currentLanguage == 'ar' ? arOf(nameKey) : nameKey;

  /// True when the row says what it waits on, which is what turns a not
  /// computed row from a complaint into a step.
  bool get hasFillIn => fillInEn.isNotEmpty || fillInAr.isNotEmpty;

  /// The fill-in line in the page's language. A row that carries one language
  /// only prints that one rather than nothing: a line in the other language is
  /// still the step, and a blank line is worse than a red mark.
  String fillIn() {
    if (currentLanguage == 'ar') {
      // The English fallback is looked up before it is printed. It used to be
      // printed raw, so every row built without an Arabic line showed English
      // inside an Arabic page - and the dictionary could hold the sentence all
      // along without any row reaching it.
      return fillInAr.isNotEmpty ? ltrRefs(fillInAr) : arOf(fillInEn);
    }
    return fillInEn.isNotEmpty ? fillInEn : fillInAr;
  }

  /// The note in the page's language. An Arabic page with no Arabic note falls
  /// back to the English one rather than to a blank line: a row that prints
  /// nothing under its verdict reads as a row with nothing to say, and some of
  /// the engine's checks held no Arabic note when this line was written - the
  /// count was 43 then and it is a count of the engine at that moment, so it is
  /// not repeated here. The same fallback [fillIn] already had, for the same
  /// reason.
  // No direction marks here: the note is the sentence, and the row that prints
  // it isolates the run. A mark inside the string travels into every comparison
  // and every export that reads it.
  /// The isolation is at the point the row is read out, and not in the text.
  ///
  /// A clause number written into an Arabic sentence by hand is still text, and
  /// the next one will be written by hand too: `noteAr` holds the sentence as
  /// the engine wrote it, and this is where it is made printable. The English
  /// fallback is left alone - it is a whole Latin sentence, and isolating it
  /// word by word draws the marks the report used to show.
  String note() {
    // A key is resolved here, at the moment the row is read out, so the screen
    // and the sheet print the same sentence from the same entry. A row that
    // carries a key never falls back to `noteEn` on an Arabic page: a missing
    // entry is a missing entry, and printing English over it hides the gap.
    if (noteKey.isNotEmpty) return docTrf(currentLanguage, noteKey, noteArgs);
    if (currentLanguage != 'ar') return noteEn;
    if (noteAr.isNotEmpty) return ltrRefs(noteAr);
    // An English sentence on an Arabic page reads as finished work in the
    // wrong language, and nothing fails: that is the leak this row used to
    // be. The gap is printed as a gap instead, and `noteEn` stays on the object
    // for the sheet printed in English.
    return docTrf(currentLanguage, kNoteNotTranslated, const <String>[]);
  }

  /// How much of the allowance the value uses, in one direction of reading:
  /// 1.0 is exactly at the limit and anything above 1.0 is over it, for a floor
  /// and a ceiling alike.
  ///
  /// A floor is met by a value at or above the limit, so the ratio is limit over
  /// value; a ceiling is met by a value at or below it, so the ratio is value
  /// over limit. The other way round for a ceiling is what made a 200 mm
  /// stirrup spacing against a 75 mm minimum read as 267 % of a limit.
  ///
  /// Null when either side is missing, or when the row is qualitative - a ratio
  /// there would be an invention.
  double? get ratio {
    if (qualitative) return null;
    // The named pair first, and in the row's own direction: a ceiling is met by
    // a provided value at or under its requirement, so the ratio is provided
    // over requirement; a floor is met by a provided value at or above it, so
    // the ratio is requirement over provided. Either way the number is the
    // utilisation an engineer reads - at or under 1.0 is met.
    //
    // The pair used to be read one way only, provided over requirement, and
    // that was right for every ceiling row and wrong for every floor row: a
    // floor row that meets its requirement by 3.8 % printed 1.038 and read as
    // 3.8 % over. The direction is the row's, not the formula's.
    if (provided != null && requirement != null) {
      final double have = provided!, need = requirement!;
      if (atMost) {
        if (need == 0) return have == 0 ? 0 : double.infinity;
        return have / need;
      }
      if (have == 0) return need == 0 ? null : double.infinity;
      return need / have;
    }
    final v = value, l = limit;
    if (v == null || l == null || v == 0 || l == 0) return null;
    // A floor against a non-positive value is not met, and it is not a small
    // ratio either: dividing the limit by -2.8 gave -5.7, and every reader of a
    // ratio reads "at or under 1" as met. Infinity says the same thing the
    // verdict does.
    if (!atMost && v < 0) return double.infinity;
    return atMost ? v / l : l / v;
  }

  /// True only when the row states a verdict the engineer can act on: a
  /// comparison that happened, in one direction or the other.
  bool get isComparable => ratio != null;
}
