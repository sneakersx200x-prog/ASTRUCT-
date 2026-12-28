// Arabic sentences out of the stair must not carry English words inside them.
//
// A missing dictionary key falls back to the English sentence, and when that
// sentence is placed inside an Arabic one the result reads as Arabic with
// English in the middle: «مش بيدخل: 19 risers of 163 mm … going». The language
// guard counts Arabic sentences per file and cannot see it - the sentence is
// Arabic, the leak is one level down, in the half that was never written.
//
// Units, symbols and clause references are not English words and are allowed:
// mm, kN, Eq, PDF, the equations and the section symbols are what the engineer
// reads in both languages.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

const _allowed = {
  'mm', 'cm', 'm', 'kN', 'kNm', 'MPa', 'kg', 'N', //
  'Eq', 'PDF', 'phi', 'alpha', 'xi', 'mu', 'prime',
  'span', 'L', 'I', 'M', 'w', 'As', 'A', 'f', 'cu', 'y', 'c', 'g', 'k', 'cr',
  'max', 'min', 'R', 'T', 'D', 'e6', 'mm2', 'm2', 'h', 'hr', 'N/mm2',
};

final _arabic = RegExp(r'[\u0600-\u06FF]');
final _latinWord = RegExp(r'[A-Za-z]{2,}');

Iterable<String> _englishIn(String s) sync* {
  if (!_arabic.hasMatch(s)) return;
  for (final m in _latinWord.allMatches(s)) {
    final w = m.group(0)!;
    if (!_allowed.contains(w)) yield w;
  }
}

void main() {
  setUp(() => useLanguageForSession('ar'));

  test('the space solver says it in Arabic, all of it', () {
    final cases = <(StairSpaceInput, double)>[
      (const StairSpaceInput(), 3000),
      (
        const StairSpaceInput(openingLengthMm: 2000, openingWidthMm: 1200),
        3000,
      ),
      (const StairSpaceInput(), 4200),
      (const StairSpaceInput(openingLengthMm: 5200), 3000),
      (const StairSpaceInput(), 6000),
    ];
    final leaks = <String>[];
    for (final (i, heightMm) in cases) {
      final r = StairSpaceSolver.solve(
        i,
        project: stairProjectAtStoreyHeightMm(heightMm),
      );
      for (final s in [r.verdict, for (final f in r.refusals) f.message]) {
        leaks.addAll(_englishIn(s));
      }
    }
    expect(leaks, isEmpty, reason: 'English inside an Arabic sentence: $leaks');
  });

  test('the flight the engine designs says it in Arabic, all of it', () {
    final r = StairEngine.run(const StairInput(landingSupport: LandingSupport.beam, fcu: 25, fy: 400, coverMm: 20));
    final leaks = _englishIn(r.thicknessVerdict).toList();
    expect(leaks, isEmpty, reason: 'English inside an Arabic sentence: $leaks');
  });
}
