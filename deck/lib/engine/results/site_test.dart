// A site test: what the engineer does on site, kept in the same shape as a
// check so one tab can hold both.
//
// A check compares this project's number with a limit. A site test does not
// compare anything: the clause states a condition and how often it is looked
// at, and the row says whether the app carries it. Its source is still a clause
// and a printed page, because a test nobody can find in the code is a test the
// engineer has to take on trust.
import '../../l10n/l10n.dart';
import '../input/text/language.dart';
import 'check.dart';
import 'check_text.dart';
import 'source_ref.dart';

class SiteTest {
  const SiteTest({
    required this.nameKey,
    required this.source,
    required this.verdict,
    this.id = '',
    this.elementId = '',
    this.conditionEn = '',
    this.conditionAr = '',
    this.frequencyEn = '',
    this.frequencyAr = '',
    this.noteEn = '',
    this.noteAr = '',
  });

  final String nameKey;

  /// The key this row is followed by inside its element. Not printed.
  final String id;

  /// The element family the test belongs to. Not printed.
  final String elementId;

  /// The clause and the printed page the test comes from.
  final SourceRef source;

  /// What has to hold for the test to apply: the stated condition the clause
  /// puts on it. Empty where the clause puts none.
  final String conditionEn, conditionAr;

  /// How often the test is done, when the clause says: at the pour, before
  /// loading, every storey. Empty where the clause does not say.
  final String frequencyEn, frequencyAr;

  /// The state of this row in the app. The same seven words a check uses: a
  /// test the engine does not carry is NOT CHECKED BY THE ENGINE, and one that
  /// does not apply to this design is NOT APPLICABLE. Neither is a pass.
  final CheckVerdict verdict;

  final String noteEn, noteAr;

  /// The name in the page's language: the key is the English, the dictionary
  /// holds the Arabic. `arOf` alone printed Arabic on every page.
  String name() => currentLanguage == 'ar' ? arOf(nameKey) : nameKey;

  String condition() => _t(conditionEn, conditionAr);

  String frequency() => _t(frequencyEn, frequencyAr);

  String note() => currentLanguage == 'ar' ? noteAr : noteEn;

  bool get hasCondition => conditionEn.isNotEmpty || conditionAr.isNotEmpty;

  bool get hasFrequency => frequencyEn.isNotEmpty || frequencyAr.isNotEmpty;

  /// One language, falling back to the other: a row that carries one of the two
  /// prints that one rather than nothing.
  String _t(String en, String ar) => currentLanguage == 'ar'
      ? (ar.isNotEmpty ? ar : en)
      : (en.isNotEmpty ? en : ar);
}

/// What one site test prints, taken off the model rather than rebuilt by a
/// screen. Same rule as a check's row: an absent condition or frequency reads
/// as a dash, never as a blank.
class SiteTestText {
  const SiteTestText({
    required this.name,
    required this.condition,
    required this.frequency,
    required this.verdict,
    required this.source,
    required this.note,
  });

  factory SiteTestText.of(SiteTest test) => SiteTestText(
    name: test.name(),
    condition: test.hasCondition ? test.condition() : kNoCell,
    frequency: test.hasFrequency ? test.frequency() : kNoCell,
    verdict: test.verdict.label(),
    source: test.source.label,
    note: test.note(),
  );

  final String name, condition, frequency, verdict, source, note;

  List<String> cells() => <String>[name, condition, frequency, verdict, source];

  String line() =>
      <String>[...cells(), if (note.isNotEmpty) note].join(' · ');
}
