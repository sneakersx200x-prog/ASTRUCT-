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
import '../input/text/language.dart';
import 'source_ref.dart';

/// How a check came out. Seven states, because "no" is seven different answers.
enum CheckVerdict {
  /// Compared against its limit and inside it.
  pass('PASS', 'عدّى'),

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

/// One check, as the element's own engine made it.
class Check {
  const Check({
    required this.nameEn,
    required this.nameAr,
    required this.verdict,
    required this.source,
    this.value,
    this.limit,
    this.noteEn = '',
    this.noteAr = '',
    this.evidence = CheckEvidence.calculation,
    this.atMost = false,
    this.qualitative = false,
    this.unit = '',
  });

  final String nameEn, nameAr;

  /// This project's number. Null when the check was not computed, which is the
  /// honest state and not a zero: a zero would compare as a number.
  final double? value;

  /// The limit it was compared with, in [unit]. Null where the check has no
  /// numeric limit to state.
  final double? limit;

  final String unit;

  final CheckVerdict verdict;

  /// The clause and the printed page, or the word that says there is none.
  final SourceRef source;

  final String noteEn, noteAr;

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

  String name() => currentLanguage == 'ar' ? nameAr : nameEn;

  String note() => currentLanguage == 'ar' ? noteAr : noteEn;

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
    final v = value, l = limit;
    if (v == null || l == null || v == 0 || l == 0) return null;
    return atMost ? v / l : l / v;
  }

  /// True only when the row states a verdict the engineer can act on: a
  /// comparison that happened, in one direction or the other.
  bool get isComparable => ratio != null;
}
