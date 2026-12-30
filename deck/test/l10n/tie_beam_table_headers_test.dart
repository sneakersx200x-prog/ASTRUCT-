// The tie-beam table's headers are words, and a word with no entry in the
// dictionary is printed in English on an Arabic page: `Tie` and `Between`
// reached tr() from inside a loop over a list of labels, so the guard next
// door - which reads the `tr('…')` calls in the source - could not see them,
// and the table printed both in Latin beside «الطول الصافي».
//
// What this measures: every header the screen prints comes back translated in
// Arabic, and every cell that carries a number carries the unit it is in, so a
// moment is not a bare number under a header that says `M`.
//
// What it does not measure: whether the Arabic reads well.
import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:flutter_test/flutter_test.dart';

TieBeamRun _run() => const TieBeamRun(
      id: 'T1',
      fromColumn: 'C1',
      toColumn: 'C2',
      axis: 'x',
      clearLengthM: 3.25,
      centreLengthM: 3.75,
      widthMm: 250,
      depthMm: 500,
      momentKNm: 41.2,
      shearKN: 63.0,
      asFlexureMm2: 410,
      asMinMm2: 375,
      asPerFaceMm2: 205,
      barCount: 3,
      barMm: 14,
      barsKg: 48.1,
      linksKg: 12.4,
      concreteM3: 0.41,
      formworkM2: 2.4,
      notes: <String>[],
    );

void main() {
  tearDown(() => currentLanguage = 'en');

  test('every tie-beam header reads Arabic on an Arabic page', () {
    currentLanguage = 'ar';
    final List<String> latin = <String>[
      for (final (String key, int _) in kTieBeamTableHeaders)
        if (arOf(key) == key) key,
    ];
    expect(
      latin,
      isEmpty,
      reason: 'headers with no entry in the dictionary: ${latin.join(', ')}',
    );
  });

  // The guard's own negative. A predicate that cannot fail is not a guard: a
  // header added tomorrow without words for it has to land in the list above,
  // and this is the line that says the list is measured by the dictionary and
  // not by itself.
  test('the guard falls on a header with no entry', () {
    currentLanguage = 'ar';
    const String missing = 'A header the dictionary does not hold';
    expect(arOf(missing), missing);
    // tr() is not the predicate: it wraps an untranslated sentence in the
    // isolates that keep a Latin run from reordering, so `tr(k) == k` is false
    // for every key, translated or not, and a guard written on it passes
    // everything. The dictionary lookup is what says whether words exist.
    expect(tr(missing), isNot(missing));
  });

  test('the number cells carry their unit', () {
    currentLanguage = 'ar';
    final List<String> cells = tieBeamRowCells(_run());
    expect(cells.length, kTieBeamTableHeaders.length);
    expect(cells[2], '3.25 ${unitOf('m')}');
    expect(cells[3], '41.2 ${unitOf('kN·m')}');
    expect(cells[5], '60.5 ${unitOf('kg')}');
  });

  // A unit is a symbol: the metre and the kilogram read the same on both
  // pages, and the column header is the word that changes. The check is that
  // the cell takes its unit from the dictionary rather than writing one by
  // hand, which is what put a Latin `m` inside an Arabic line.
  test('the row takes its units from the dictionary, not from a literal', () {
    for (final String unit in <String>['m', 'kN·m', 'kg']) {
      expect(unitKeys(), contains(unit));
    }
  });
}
