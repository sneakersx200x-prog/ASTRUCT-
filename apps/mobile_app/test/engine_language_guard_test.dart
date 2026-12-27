import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One guard over every engine in the app.
///
/// The rule the engineer's screens depend on: a sentence the engine hands to a
/// screen has to exist in the screen's language. Where the engine builds the
/// sentence with its own numbers inside it, the twin is written beside it and
/// `pickText` chooses. Where it cannot, the Arabic stays until the engine is
/// converted - and this guard is what keeps that debt from growing in the dark,
/// and what stops a converted engine from sliding back.
///
/// It refuses, for every engine:
///   - a new Arabic sentence in a file that has not been converted (the ceiling
///     below is the debt as it stands, and it may only come down);
///   - an Arabic sentence in a converted file that sits outside a pair;
///   - a pair whose English half carries Arabic letters or an Arabic-Indic
///     digit, which is the half that prints as a broken line on an English
///     screen, and a pair with no Arabic half at all.
const _converted = [
  'lib/seismic_engine.dart',
  'lib/slab_engine.dart',
  'lib/influence/truss_custom.dart',
  'lib/influence/frame_model.dart',
  'lib/influence/frame_system.dart',
];

/// Arabic sentences each engine holds today. A number here is debt, not a
/// target: it goes down when a file is converted, and this map is edited with
/// it. A file that is not listed has to hold none.
// Counted outside pairs: a pair carries both languages and is not debt.
// 27 Dec: the count moved from literals-in-the-file to literals-outside-a-pair,
// which is the number that actually falls when an engine is converted.
/// Arabic that sits inside a `pickText` pair. It is not the debt the first
/// map measures - it is debt deferred: the file still holds the sentence, so
/// the end state (an engine with no Arabic in it at all) is not reached until
/// the pair becomes a key in the dictionary. Counted here so it cannot be
/// forgotten, and it comes down with the migration, not with the writing.
const _paired = <String, int>{
  'lib/influence/frame_model.dart': 12,
  'lib/influence/frame_system.dart': 47,
  'lib/influence/truss_custom.dart': 19,
  // 143 on 27 Dec: the writing pass moved five bare sentences into pairs, which
  // is what raises this number; the migration to dictionary keys is what lowers
  // it, and it goes to zero with the rest.
  'lib/seismic_engine.dart': 143,
  'lib/slab_engine.dart': 21,
};

const _debt = <String, int>{
  'lib/aggregate_engine.dart': 134,
  'lib/beam_engine.dart': 5,
  'lib/column_engine.dart': 16,
  'lib/combination_engine.dart': 23,
  // 4 -> 11 on 26 Dec: the dowel's route sentence now comes out in both
  // languages (anchorageRoute / anchorageRouteAr), which is the direction the
  // owner asked for - an engine hands the screen a rule it can print in the
  // page's language instead of an English sentence it cannot translate. The
  // three Arabic branches are three sentences; the ceiling carries them until
  // the file is converted, and it goes down with the rest.
  'lib/footing_engine.dart': 10,
  'lib/geotech_engine.dart': 175,
  'lib/loads_engine.dart': 3,
  'lib/pile_cap_engine.dart': 3,
  'lib/portal_frame_engine.dart': 2,
  'lib/punching_engine.dart': 1,
  // 160 -> 185 at 1890e855 (the merge brought 25), then 185 -> 175 on 2026-12-27
  // when the eleven system names moved to the dictionary. It only goes down - a
  // guard that is red at its base cannot report the growth it exists to catch.
  // todo-01MATJYK5YT2FTPK5EY2R3BNK6
  'lib/torsion_engine.dart': 0,
  'lib/wall_engine.dart': 15,
  // 143 -> 138 on 2026-12-27: the two clause 6-8-3-2 notes now go through the
  // dictionary as trf templates, so the Arabic left the engine.
  'lib/walls_engine.dart': 138,
};

final _arabic = RegExp(r'[\u0600-\u06FF]');
final _arabicDigit = RegExp(r'[\u0660-\u0669]');
/// A literal with an Arabic letter in it that is not the clause's own item
/// letter. «(6-8-3-7 أ, p.6-93)» is an English sentence quoting a clause, and
/// counting it as an Arabic sentence made `coupling_beam_engine` look like a
/// file of five Arabic sentences when it holds none.
final _arabicLiteral = RegExp(r"'[^'\n]*[\u0621-\u063A\u0641-\u06FF][^'\n]*'");

/// Every engine file, plus the converted ones whatever they are called: the
/// influence engines are `truss_custom`, `frame_model` and `frame_system`, and
/// a guard that only looked for the `_engine` suffix would skip exactly the
/// files it is here to protect.
List<String> _engines() {
  final out = <String>{..._converted};
  for (final e in Directory('lib').listSync(recursive: true)) {
    if (e is! File) continue;
    if (!e.path.endsWith('_engine.dart')) continue;
    out.add(e.path);
  }
  return out.toList()..sort();
}

/// Each `pickText(...)` call as its two halves, split at the comma that
/// separates the arguments - not at the first comma in the text, which sits
/// inside sentences like "(i, j)".
List<(int, int, String, String)> _pairs(String src) {
  final out = <(int, int, String, String)>[];
  // `pickText(ar, en)` and `tpl(en, ar, args)` are both a sentence written in
  // two languages in one place. The guard read only the first, so every `tpl`
  // pair counted as bare Arabic debt that had already been paid.
  final starts = <int>[
    for (var at = src.indexOf('pickText(');
        at >= 0;
        at = src.indexOf('pickText(', at + 1))
      at,
    for (var at = src.indexOf('tpl(');
        at >= 0;
        at = src.indexOf('tpl(', at + 1))
      at,
  ]..sort();
  for (final at in starts) {
    final open = src.indexOf('(', at);
    var i = open;
    var depth = 0;
    var comma = -1;
    for (; i < src.length; i++) {
      if (src[i] == '(') depth++;
      if (src[i] == ')') {
        depth--;
        if (depth == 0) break;
      }
      // The separator is the comma that starts the second half, not the first
      // comma in the text: a symbol carries one of its own («V_S,30»), and
      // splitting there read a pair as having no Arabic half at all.
      if (src[i] == ',' && depth == 1 && comma < 0) {
        var k = i + 1;
        while (k < src.length && (src[k] == ' ' || src[k] == '\n')) {
          k++;
        }
        if (k < src.length && (src[k] == "'" || src[k] == '"')) comma = i;
      }
    }
    if (i >= src.length) continue;
    out.add((
      at,
      i,
      comma < 0 ? src.substring(open, i) : src.substring(open, comma),
      comma < 0 ? '' : src.substring(comma, i),
    ));
  }
  return out;
}

String _withoutPairs(String src, List<(int, int, String, String)> pairs) {
  final out = StringBuffer();
  var at = 0;
  for (final (a, b, _, _) in pairs) {
    out.write(src.substring(at, a));
    at = b + 1;
  }
  out.write(src.substring(at));
  return out.toString();
}

/// A string literal that is an English sentence carrying a clause reference in
/// Arabic: `cl. 7-3-3-1 item ب`, `4-2-5-1-ج`, `6-3-1-6 (٢)`. The line prints on
/// an English screen with a letter that belongs to the other language in it.
///
/// The pair check below only sees `pickText(ar, en)` arguments. These sentences
/// are single literals in a file that has not been converted, so nothing looked
/// at them: twelve clause references in English lines, and a rendered cap row
/// that read `cl ٤-٢-٥-١-ج` on an English screen.
final _latinSentence = RegExp(r"'([^'\n]*)'");
final _interpolation = RegExp(r'\$\{.*\}');
final _latinLetter = RegExp(r'[A-Za-z]');

/// The single-quoted literals on one line that are English sentences with an
/// Arabic character left in them. `${...}` is stripped first: the code inside an
/// interpolation is not part of the sentence.
List<String> _mixedSentences(String line) {
  final out = <String>[];
  for (final m in _latinSentence.allMatches(line)) {
    final text = m.group(1)!;
    // The clause's own item letter is part of the reference, not a word left
    // untranslated: «cl 4-2-1-2-4 item ج» is how the code prints that clause,
    // and a Latin letter there would send the reader to a clause that does not
    // exist. Taken out before counting, so the reference stays as it is.
    final bare = text
        .replaceAll(_interpolation, '')
        .replaceAll(RegExp(r'[أبجد]'), '');
    final latin = _latinLetter.allMatches(bare).length;
    final arabic = _arabic.allMatches(bare).length;
    final digits = _arabicDigit.allMatches(bare).length;
    // A line that carries both languages on purpose, with '|' between them, is
    // a different shape and not this one.
    if (bare.contains('|')) continue;
    if (latin >= 12 && arabic <= 4 && (arabic > 0 || digits > 0)) {
      out.add(text);
    }
  }
  return out;
}

void main() {
  // The split the guard reads a pair with: the comma that starts the second
  // half, not the first comma in the text. A symbol like V_S,30 carries one of
  // its own, and splitting there made a converted engine look unconverted.
  test('a pair splits at the comma that starts the English half', () {
    const src =
        "pickText('V_S,30 = H_s / Σ(h_i/V_i) م/ث', 'V_S,30 = H_s / Σ(h_i/V_i) m/s')";
    final pairs = _pairs(src);
    expect(pairs, hasLength(1));
    final (_, _, ar, en) = pairs.single;
    expect(ar, contains('م/ث'));
    expect(en, contains('m/s'));
  });

  test('every engine: no new Arabic sentence, and no broken English half', () {
    final engines = _engines();
    expect(engines, isNotEmpty, reason: 'no engine found under lib/');

    final problems = <String>[];
    for (final path in engines) {
      final src = File(path).readAsStringSync();
      final pairs = _pairs(src);
      final bare = _withoutPairs(src, pairs);

      // The two numbers, printed for every engine on every run: what is left to
      // write (bare), and what sits inside a pair waiting to move into the
      // dictionary (paired). Both have to reach zero; a number that is not
      // printed is a number nobody is bringing down.
      int countOf(String text) => _arabicLiteral.allMatches(text).where((m) {
        // The clause's own item letter is a reference, not a sentence.
        final t = m.group(0)!.replaceAll(RegExp(r'[أبجد]'), '');
        return _arabic.hasMatch(t);
      }).length;
      final count = countOf(bare);
      final paired = countOf(src) - count;
      // ignore: avoid_print
      print('$path: bare=$count paired=$paired');

      if (_converted.contains(path)) {
        if (count > 0) {
          problems.add('$path: a converted engine holds $count Arabic '
              'sentences outside a pair');
        }
        final pairedCeiling = _paired[path] ?? 0;
        if (paired > pairedCeiling) {
          problems.add(
            '$path: $paired Arabic sentences sit inside a pair, the ceiling is '
            '$pairedCeiling - a pair is debt deferred, and it moves into the '
            'dictionary, not into a second pair',
          );
        }
      } else {
        final ceiling = _debt[path] ?? 0;
        if (count > ceiling) {
          problems.add(
            '$path: $count Arabic sentences, the ceiling is $ceiling - a new '
            'sentence needs its English twin beside it, and the ceiling comes '
            'down when the file is converted',
          );
        }
      }

      for (final line in bare.split('\n')) {
        for (final text in _mixedSentences(line)) {
        problems.add(
            '$path: an English sentence carries an Arabic clause reference - '
            '${text.substring(0, text.length.clamp(0, 70))}',
          );
        }
      }

      for (final (a, _, first, second) in pairs) {
        // `pickText(ar, en)` writes the Arabic half first and `tpl(en, ar,
        // args)` writes it second. Which half carries it is the call's shape,
        // not a fault: the pair is wrong when neither half is Arabic, or when
        // the English half has Arabic letters left in it.
        final firstAr = _arabic.hasMatch(first);
        final secondAr = _arabic.hasMatch(second);
        final ar = firstAr ? first : second;
        final en = firstAr ? second : first;
        if (!firstAr && !secondAr) {
          problems.add('$path: a pair with no Arabic half at $a');
        }
        if (ar.trim().isEmpty) {
          problems.add('$path: a pair with an empty Arabic half at $a');
        }
        if (en.trim().isEmpty) {
          problems.add('$path: a pair with no English half at $a');
        }
        if (firstAr && secondAr) {
          problems.add('$path: both halves of a pair carry Arabic at $a');
        }
        if (_arabic.hasMatch(en)) {
          problems.add('$path: an English half carries Arabic letters at $a');
        }
        if (_arabicDigit.hasMatch(en)) {
          problems.add(
            '$path: an English half carries an Arabic-Indic digit at $a',
          );
        }
      }
    }

    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}

