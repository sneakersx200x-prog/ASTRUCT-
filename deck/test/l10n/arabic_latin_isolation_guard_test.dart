// A Latin run inside an Arabic sentence is laid out by the line's direction
// unless it is isolated: the brackets around it swap sides and the separator
// lands between the wrong two names. It happened on the crack card -
// «(f_cu · f_y)» printed with its opening bracket after the first name.
//
// The guard reads the library's own Arabic strings and counts the ones that
// carry a bracketed Latin group with no isolate around it. It is not a proof
// that every remaining one is wrong: the count is measured here, the cap below
// is that number, and it may only go down. A string built by interpolation
// cannot be decided from source, so it is counted and printed too.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');
final RegExp _isolated = RegExp(r'[\u2066\u2068][^\u2069]*[\u2069]');
final RegExp _bracketedLatin =
    RegExp(r'\([^)]{0,80}[A-Za-z][^)]{0,80}\)|\[[^\]]{0,80}[A-Za-z][^\]]{0,80}\]');
final RegExp _literal = RegExp(r"'([^'\\\n]{4,400})'");


/// The units and symbols the dictionary prints as they are. Written out, not
/// hidden in a pattern: a reader who sees this list knows that a new symbol
/// has to be added here, and a reader who does not see it would think the
/// guard was guessing.
const Set<String> kSymbols = <String>{
  'mm', 'cm', 'm', 'km', 'MPa', 'kPa', 'kN', 'kg', 't', 'm2', 'm3', 'mm2',
  'mm3', 'deg', 'kNm', 'kN.m', 'kg/m3', 'kN/m2', 'N/mm2',
};

/// A symbol, a reference or a code: the Latin this project keeps Latin.
bool _isSymbolic(String run) {
  final String t = run.trim();
  if (t.isEmpty) return true;
  if (kSymbols.contains(t)) return true;
  // A_creq, f_cu, P_u, mm2: an identifier with an underscore in it.
  if (t.contains('_')) return true;
  // 6-8-3-3-1, p.6-91, S-08a, B-B, X1, RB1, 4Ø16, 2Ø8@200: a code, a reference
  // or a bar mark - it carries a digit, a dash, a dot or a diameter sign.
  if (RegExp(r'[0-9]').hasMatch(t)) return true;
  if (RegExp(r'[.\-@Ø×/]').hasMatch(t)) return true;
  // X1, RB1, MPa, A_s - and, by the same rule, a short English word: `the`,
  // `not`, `for` are four letters or fewer and pass as symbols. That is a
  // hole in the threshold, written here so nobody reads this guard as
  // catching every word: a lone `not` on an Arabic page is not caught.
  if (t.length <= 4) return true;
  return false;
}

/// Does this string print an English word?
///
/// What it measures: English words written into a string the reader sees.
/// What it does not measure: a variable that holds English. `labelEn` reads
/// exactly like `labelAr` from the source, and no source guard can tell them
/// apart - the tree guard covers that, on the screens it walks.
bool _printsEnglish(String bare) {
  for (final RegExpMatch m in RegExp(r'[A-Za-z][A-Za-z0-9_.\-]*').allMatches(bare)) {
    if (!_isSymbolic(m.group(0)!)) return true;
  }
  return false;
}

void main() {

  test('a symbol is not English, and a sentence is', () {
    // The symbols and references this project keeps Latin. None of these is a
    // word on the page, and a guard that counted them would ask for a hundred
    // healthy lines to change.
    for (final String s in <String>[
      'A_creq', 'f_cu', 'P_u', 'M_max', 'A_s',
      '6-8-3-3-1 (ب) p.6-91',
      'mm', 'cm', 'm', 'MPa', 'kN', 'kg', 'm3', 'mm2',
      'Ø12', '4Ø16', '2Ø8@200',
      'X1', 'S-08a', 'B-B', 'RB1',
    ]) {
      expect(_printsEnglish('نص عربي $s هنا'), isFalse,
          reason: '$s is a symbol or a reference, not English');
    }
    // The English the reader would meet on an Arabic page.
    for (final String s in <String>[
      '7 of 7 beam lines have no designed depth',
      'the columns have no stated ends',
      'not computed',
      'the allowable bearing pressure is not entered',
    ]) {
      expect(_printsEnglish('نص عربي $s هنا'), isTrue,
          reason: '"$s" is English on an Arabic page');
    }
  });

  test('a bracketed Latin group in an Arabic string is isolated', () {
    var offences = 0;
    var tier2 = 0;
    var undecidable = 0;
    final worst = <String, int>{};
    final group = RegExp(r'\(([^)]{0,80})\)|\[([^\]]{0,80})\]');
    // A list separator, not a division sign: «f_cu · f_y» is two names and
    // reads wrong, «f_cu/gamma_c» is a formula and reads the way a formula
    // reads. Counting the slash as a separator put thirty formulas in the tier
    // that was supposed to be the defect.
    final separator = RegExp(r'[·,]');
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      // A comment is not printed text. A doc comment quoting the clause
      // - `/// L/360, cl. 4-3-1-3-2 item (ب)` - reached the count as a group
      // that no reader ever sees, and a guard that reports work nobody has to
      // do is a guard whose number stops being believed. Whole-line comments
      // come out before anything is matched.
      // The escape text is what the compiler reads as a mark: `\u2066` in the
      // source is U+2066 in the string. Without this the guard saw the six
      // characters of the escape and counted `$dirAr` beside it as Latin typed
      // into the sentence - so a note that isolated its variable the correct
      // way, with an escape because the analyzer asks for one, scored worse
      // than a note that did not isolate it at all. The guard has to read the
      // code the compiler reads.
      final src = f
          .readAsStringSync()
          .replaceAll(r'\u2066', '\u2066')
          .replaceAll(r'\u2067', '\u2067')
          .replaceAll(r'\u2068', '\u2068')
          .replaceAll(r'\u2069', '\u2069')
          .split('\n')
          .where((String l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      // An interpolated string cannot be decided from source: the value is
      // built at run time, and the guard says so instead of guessing.
      for (final m in RegExp(r"'[^'\n]*\$[^'\n]*'").allMatches(src)) {
        final lit = m.group(0)!;
        // An isolate mark is formatting, not text: it tells the renderer that
        // a Latin run is a run, and a guard that counts it as undecidable
        // punishes the fix. The marks come out before the string is judged, so
        // a string that is genuinely undecidable still shows up on its own.
        // The slots come out first, the same rule the groups below already
        // use: a value a helper produces is the helper's text, not Latin typed
        // inside this sentence. What is left is what the author wrote, and if
        // no Latin is left in it the string is decided - the sentence is
        // Arabic with a number dropped into it.
        final bare = lit
            .replaceAll(_isolated, '')
            // A slot that calls a formatter is the helper's text: the digits it
            // returns are numbers, not Latin typed in this sentence. A bare
            // `$name` stays counted - that slot can hold an English identifier,
            // and nothing in the source says it does not.
            .replaceAll(RegExp(r'\$\{[^}]*\([^}]*\}'), '\u2063')
            // A `${...}` is an expression, and an expression is code. What
            // the reader sees is its result, or the string literals written
            // inside it. The expression's own identifiers - `ok`,
            // `m.verticalBarOk`, `bestKind?.labelAr` - are not words on the
            // page, and counting them reported forty-five Arabic lines as
            // Latin.
            //
            // What this rule cannot see: a variable whose value is English.
            // `labelEn` reads exactly like `labelAr` from the source. That is
            // the tree guard's job, not this one's - see the header.
            .replaceAllMapped(RegExp(r'\$\{[^}]*\}'), (Match m) {
              final String slot = m.group(0)!;
              final String inside = RegExp(r'"([^"]*)"')
                  .allMatches(slot)
                  .map((RegExpMatch x) => x.group(1)!)
                  .join();
              return inside.isEmpty ? '\u2063' : inside;
            });
        if (_arabic.hasMatch(bare) && _printsEnglish(bare)) {
          undecidable++;
        }
      }
      for (final m in _literal.allMatches(src)) {
        final lit = m.group(1)!;
        if (!_arabic.hasMatch(lit)) continue;
        // An interpolation is Dart code, not printed text: `(min8, min150)` in
        // `${math.max(min8, min150)}` is a call's arguments and reached the
        // count as a list of names. The slots come out before anything is
        // matched, so the guard counts what a reader sees.
        final bare = lit
            .replaceAll(RegExp(r'\$\{[^}]*\}'), '\u2063')
            .replaceAll(_isolated, '');
        for (final g in group.allMatches(bare)) {
          final inner = (g.group(1) ?? g.group(2) ?? '').trim();
          if (!RegExp(r'[A-Za-z]').hasMatch(inner)) continue;
          offences++;
          worst[f.path] = (worst[f.path] ?? 0) + 1;
          // The tier that reads wrong: two or more Latin tokens with a
          // separator between them, and no Arabic inside the group. One token
          // has nothing to reorder, and a group holding Arabic is not a Latin
          // run at all.
          final tokens = inner
              .split(separator)
              .where((x) => RegExp(r'[A-Za-z]').hasMatch(x))
              .toList();
          if (!_arabic.hasMatch(inner) && tokens.length >= 2) tier2++;
        }
      }
    }
    // Measured on this tree. The cap may only go down: a new un-isolated group
    // fails here until someone looks at it.
    // Groups, not literals: one sentence can carry two of them.
    const int kOffenceCap = 6;
    // The tier that reads wrong today. It only goes down, and it goes down in
    // the same commit that fixes one.
    const int kTier2Cap = 0;
    const int kUndecidableCap = 53;
    // ignore: avoid_print
    print('isolation guard: groups=$offences cap=$kOffenceCap '
        'tier2=$tier2 cap=$kTier2Cap '
        'undecidable=$undecidable cap=$kUndecidableCap');
    final top = worst.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in top.take(10)) {
      // ignore: avoid_print
      print('  ${e.value}  ${e.key}');
    }
    expect(undecidable, lessThanOrEqualTo(kUndecidableCap));
    expect(tier2, lessThanOrEqualTo(kTier2Cap));
    expect(offences, lessThanOrEqualTo(kOffenceCap));
  });
}
