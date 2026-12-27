import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/bar_schedules_screen.dart';

import 'schedule_materials_fixture.dart';

import 'package:astruct/l10n.dart';
import 'package:astruct/app_state.dart';

// The schedule page is bilingual, and its notes are passed to tr() as values
// rather than as literals, so l10n_keys_test cannot see them: that test scans
// source for tr('...') calls, and a note held in a list is invisible to it.
//
// This walks the page's own element list - the same builders the page uses -
// and asserts that every sentence it can print is a key in the Arabic
// dictionary. Without it the Arabic page carries English paragraphs, which is
// exactly what happened to the slab and footing notes.


/// The Latin a translated sentence is allowed to keep, word for word.
///
/// Anything else Latin in an otherwise Arabic sentence stops the walk: it is
/// English that was never translated, sitting inside the line.
const _allowedLatin = {
  // units and their symbols
  'mm', 'cm', 'm', 'km', 'kN', 'kN.m', 'kNm', 'MPa', 'GPa', 'kg', 't', 'phi',
  'mm2', 'm2', 'm3', 'cm2', 'kg/m', 'kg/m3', 'kN/m2', 'kN/m', 'mm²', 'mm³',
  // fields the engines and the workbook use, kept as written
  'n_floors', 'b', 'd', 'h', 'As', 'As_min', 'Ac', 'Mu', 'Vu', 'Pu', 'fcu',
  'fy', 'B', 'L', 'D', 'X', 'Y', 'Z', 'S', 'C', 'G', 'W', 'F', 'R', 'T', 'M',
  // references to the printed pages, kept Latin by instruction
  'BOQ', 'D20', 'D22', 'cl', 'cl.', 'p.', 'p', 'fig', 'Fig', 'item', 'tab',
  'sec', 'No', 'OK', 'REVIEW', 'Ø', 'at', 'on', 'of', 'to', 'x',
  // engineering shorthand that is a name, not a word
  'top', 'bottom', 'long', 'short', 'along', 'face', 'stirrup',
};

/// True when every Latin run in the sentence is on the allowed list or is a
/// number, a reference like `7-3-3-1`, or a bar mark like `B2a` / `X1-1`.
bool _latinIsAllowed(String text) {
  // A name inside «…» is a name: a workbook tab, a table, a printed sheet.
  // It is quoted because it is the thing itself, and translating it would
  // send the reader looking for a tab that does not exist.
  final s = text
      .replaceAll(RegExp(r'«[^»]*»'), ' ')
      // The isolates are zero-width on a device and invisible here: left in,
      // `n_floors` reads as `n`, `_floors`, because the direction marks sit
      // between the letters. Strip them before looking at the words.
      .replaceAll(RegExp('[\u2066-\u2069\u200E\u200F]'), '');
  // A token runs through its digits: read as letters only, `B2a` split into
  // `B` and `a`, and every bar mark then looked like an English word.
  for (final m in RegExp(r'[A-Za-zØ][A-Za-zØ0-9._/_-]*').allMatches(s)) {
    // A trailing dot belongs to the sentence, not to the word: `S6.` is the
    // mark S6 and a full stop, and `cl.` is the clause. Both were read as one
    // token and both looked like English.
    final w = m.group(0)!.replaceAll(RegExp(r'[./]+$'), '');
    if (_allowedLatin.contains(w)) continue;
    if (RegExp(r'^[A-Za-z]{1,3}\d+[A-Za-z]?$').hasMatch(w)) continue; // B2a, X1
    if (RegExp(r'^Ø\d+$').hasMatch(w)) continue; // Ø10, a bar diameter
    if (RegExp(r'^[A-Za-z]\d+(-\d+)*$').hasMatch(w)) continue; // X1-1
    if (RegExp(r'^[A-Za-z]{1,3}\d+(-[A-Za-z]{1,3}\d+)+$').hasMatch(w)) {
      continue; // C1-G1, S2-B3: an element mark, not a word
    }
    // ignore: avoid_print
    return false;
  }
  return true;
}

void main() {
  // The page under test is the Arabic page, so the test has to be reading it:
  // the fixture builds a project with no language, and `isArabic` reads the
  // project, so without this the walk compares English sentences against the
  // Arabic dictionary and the result says nothing about what a reader sees.
  setUp(() {
    projectWithMaterials();
    // setLanguage, not a value on the project: AppState.language returns the
    // session's own choice first, so writing 'ar' into the project left
    // `isArabic` false and this walk compared English sentences against the
    // Arabic dictionary - the same defect the comment above describes.
    AppState.instance.setLanguage('ar');
  });

  test('every sentence the schedule page can print has an Arabic key', () {
    String norm(String s) => s
        .replaceAll('\u2068', '')
        .replaceAll('\u2069', '')
        .replaceAll(RegExp(r'\{[0-9]+\}'), '#')
        .replaceAll(RegExp(r'[\u0660-\u0669\d]+(?:\.\d+)?'), '#');
    final keys = translations.keys.map(norm).toSet();
    final missing = <String>{};
    final halfEnglish = <String>{};
    void check(String s, String where) {
      if (s.trim().length < 40) return;
      if (s.contains(r'$')) return;
      if (s.contains('\u2068')) return;
      // A sentence with no Latin letter left is already in Arabic: it was
      // translated at its print site, and there is no key for it to match.
      // Without this the walk reports an Arabic sentence as missing the moment
      // someone translates it, which is the opposite of what it is for.
      if (!RegExp(r'[A-Za-z]').hasMatch(s)) return;
      // A sentence carrying an Arabic word is already translated - but only
      // if everything Latin left in it is a thing that stays Latin: a unit, a
      // clause or page number, a field name, a symbol. One Arabic word dropped
      // into an English paragraph is not a translation, and the loose version
      // of this line would have passed it.
      if (RegExp(r'[\u0600-\u06FF]{2,}').hasMatch(s)) {
        if (_latinIsAllowed(s)) return;
        // Arabic with English left inside it: a note half translated. Real
        // debt, counted and printed rather than passed over - one of them on
        // the day the rule was tightened (2026-12-27, at 7db64aca), and the
        // ceiling only goes down. A tenth one stops this walk.
        halfEnglish.add(s);
        return;
      }
      if (!keys.contains(norm(s))) missing.add(s);
    }

    final elements = scheduleElementsForTest();
    expect(elements, isNotEmpty);
    for (final e in elements) {
      check(e.basis, '${e.code} basis');
      for (final n in e.notes) {
        check(n, '${e.code} note');
      }
      for (final r in e.rows) {
        check(r.cannotCount, '${r.mark} why-not');
      }
    }
    // ignore: avoid_print
    print('checked ${elements.length} elements, ${missing.length} missing, '
        '${halfEnglish.length} half-English / ceiling: 0');
    for (final h in halfEnglish) {
      // ignore: avoid_print
      print('half-English: $h');
    }
    expect(missing, isEmpty);
    expect(halfEnglish.length, lessThanOrEqualTo(0),
        reason: 'a note is Arabic with English left in it, and there are more '
            'of them than the one recorded on 2026-12-27 at 7db64aca:\n'
            '${halfEnglish.join('\n')}');
  });
}
