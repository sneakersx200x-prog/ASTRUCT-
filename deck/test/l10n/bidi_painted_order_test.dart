// A line on an Arabic page is drawn in the order it was written in.
//
// The defect this file exists for: `tr()` isolated each Latin word on its own,
// and a right-to-left paragraph is free to place isolated runs, so it placed
// them from its own side. `case 1: base not designed to resist moments` came
// out as «moments resist to designed not base 1: case» on the columns page, and
// an equation inside an Arabic sentence came out in pieces - `B' = B - 2e`
// printed its prime before its letter on the footings page. Both pages were
// handed the right words in the right order and the paragraph undid them.
//
// So the check is on the paint, not on the string: the words of a Latin unit
// must be painted left to right, in the order the unit holds them. A string
// that carries one isolate round the unit passes; one that carries an isolate
// round every word does not, which is the first test below - a guard that never
// saw the defect would pass it too.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

final RegExp _arabic = RegExp(
  r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
);
final RegExp _word = RegExp(r'[^\s\u2066\u2067\u2068\u2069]+');
final RegExp _reads = RegExp(r'[A-Za-z0-9]');

/// The stretches of [s] that are not Arabic and hold something to read: the
/// units a paragraph must not reorder.
List<(int, int)> _units(String s) {
  final List<(int, int)> out = <(int, int)>[];
  var i = 0;
  while (i < s.length) {
    if (_arabic.hasMatch(s[i])) {
      i++;
      continue;
    }
    var j = i;
    while (j < s.length && !_arabic.hasMatch(s[j])) {
      j++;
    }
    if (_reads.hasMatch(s.substring(i, j))) out.add((i, j));
    i = j;
  }
  return out;
}

/// The unit of [s] that does not paint in the order it is written in, or null
/// when every unit does.
String? outOfOrder(String s, {double width = 6000}) {
  final TextPainter tp = TextPainter(
    text: TextSpan(text: s, style: const TextStyle(fontSize: 14)),
    textDirection: TextDirection.rtl,
  )..layout(maxWidth: width);
  try {
    for (final (int from, int to) in _units(s)) {
      final List<(double, double)> places = <(double, double)>[];
      for (final RegExpMatch m in _word.allMatches(s.substring(from, to))) {
        // A mark or a lone bracket is placed by the paragraph and not by the
        // unit, so only the tokens that carry something to read are compared.
        if (!_reads.hasMatch(m[0]!)) continue;
        final int start = from + m.start;
        final int end = from + m.end;
        final List<TextBox> boxes = tp.getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: end),
        );
        if (boxes.isEmpty) continue;
        places.add((
          boxes.map((TextBox b) => b.top).reduce(math.min),
          boxes.map((TextBox b) => b.left).reduce(math.min),
        ));
      }
      // A line that wraps is read line by line, so the words are grouped by the
      // line they were painted on and each line is read across.
      for (var k = 1; k < places.length; k++) {
        final bool nextLine = places[k].$1 > places[k - 1].$1 + 0.5;
        final bool sameLineOutOfOrder =
            !nextLine && places[k].$2 <= places[k - 1].$2;
        if (sameLineOutOfOrder) return s.substring(from, to);
      }
    }
    return null;
  } finally {
    tp.dispose();
  }
}

/// The old rule, kept here as the thing the check has to catch: one isolate
/// round every Latin token and none round the phrase.
String perWordIsolates(String s) {
  final RegExp token = RegExp(r'[A-Za-z0-9_][A-Za-z0-9_.,:/·×%+=()\u2013-]*');
  final StringBuffer out = StringBuffer();
  var last = 0;
  for (final RegExpMatch m in token.allMatches(s)) {
    out.write(s.substring(last, m.start));
    out.write('\u2066${m[0]}\u2069');
    last = m.end;
  }
  out.write(s.substring(last));
  return out.toString();
}

String _unescape(String s) {
  final StringBuffer out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (s[i] != r'\' || i + 1 >= s.length) {
      out.write(s[i]);
      continue;
    }
    final String next = s[i + 1];
    switch (next) {
      case 'n':
        out.write('\n');
        i++;
        break;
      case 't':
        out.write('\t');
        i++;
        break;
      case 'u':
        out.write(String.fromCharCode(int.parse(s.substring(i + 2, i + 6), radix: 16)));
        i += 5;
        break;
      default:
        out.write(next);
        i++;
    }
  }
  return out.toString();
}

void main() {
  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);

  test('the check catches a phrase isolated word by word', () {
    const String chip = 'case 1: base not designed to resist moments';
    expect(outOfOrder(perWordIsolates(chip)), isNotNull,
        reason: 'a per-word isolate passed the check, so the check proves '
            'nothing about the page');
    expect(outOfOrder(tr(chip)), isNull,
        reason: 'the chip the columns page draws is out of order: ${tr(chip)}');
  });

  test('every sentence the dictionary holds paints in its own order', () {
    // A sentence with slots is isolated after the slots are filled, which is
    // what trf() does; the numbers here stand in for the ones a screen passes.
    const List<String> slots = <String>['1', '2', '3', '4', '5'];
    final List<String> offenders = <String>[];
    for (final String key in translations.keys) {
      final String line = trf(key, slots);
      final String? bad = outOfOrder(line);
      if (bad != null) offenders.add('$key -> $bad');
    }
    expect(offenders, isEmpty,
        reason: 'sentences whose Latin units paint backwards:\n'
            '${offenders.take(20).join('\n')}');
  });

  test('every English sentence in the tree paints in its own order', () {
    // The sentences an Arabic page can end up showing in English are the ones
    // the dictionary does not hold: a refusal the engine wrote, a note a check
    // carries, a label nobody translated. They are literals in lib, so they are
    // read from there - a sentence that reaches tr() as a constant is read here
    // exactly as it would be printed.
    final RegExp literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'");
    final List<String> offenders = <String>[];
    var read = 0;
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String source = e.readAsStringSync();
      for (final RegExpMatch m in literal.allMatches(source)) {
        final String text = _unescape(m.group(1)!);
        if (text.length < 12 || text.length > 600) continue;
        if (_arabic.hasMatch(text)) continue;
        if (!RegExp(r'[A-Za-z]').hasMatch(text)) continue;
        if (text.split(RegExp(r'\s+')).length < 3) continue;
        if (text.contains(r'$')) continue;
        if (text.startsWith('%')) continue;
        if (isFormula(text)) continue;
        read++;
        final String? bad = outOfOrder(trf(text, const <String>['1', '2', '3']));
        if (bad != null) {
          final int line = source.substring(0, m.start).split('\n').length;
          offenders.add('${e.path}:$line -> $bad');
        }
      }
    }
    expect(read, greaterThan(200),
        reason: 'the scan read $read sentences; it is not reading the tree');
    expect(offenders, isEmpty,
        reason: 'English sentences that paint backwards on the Arabic page:\n'
            '${offenders.take(20).join('\n')}');
  });
}
