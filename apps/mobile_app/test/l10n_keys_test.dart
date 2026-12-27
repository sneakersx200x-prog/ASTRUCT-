import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/l10n.dart';


// Every literal a screen hands to tr() is a key, or the screen prints English
// in Arabic.
//
// This used to check only literals of 60 characters or more, and its scanner
// started at the character after `tr(`, so a call with a comment between the
// paren and the literal parsed as nothing and was skipped in silence. It
// printed "checked 222 long sentences, 0 missing" over 311 literals that had no
// Arabic at all. A guard that checks a subset and reports zero is worse than no
// guard, because zero is the number everyone trusts.
//
// So: every call, every length, and a comment is not an excuse to skip. A
// literal with an interpolation cannot be a dictionary key, so it is counted
// and reported separately rather than passed over.

/// The value of one Dart string literal starting at [i] (at its opening quote).
/// Returns null when there is no literal there.
(String, int)? _stringAt(String src, int i) {
  var raw = false;
  if (src[i] == 'r' &&
      i + 1 < src.length &&
      (src[i + 1] == "'" || src[i + 1] == '"')) {
    raw = true;
    i++;
  }
  final q = src[i];
  final triple = src.startsWith(q * 3, i);
  i += triple ? 3 : 1;
  final end = triple ? q * 3 : q;
  final out = StringBuffer();
  while (i < src.length) {
    if (src.startsWith(end, i)) return (out.toString(), i + end.length);
    final c = src[i];
    if (c == r'\' && !raw) {
      i++;
      if (i >= src.length) break;
      final n = src[i];
      switch (n) {
        case 'n':
          out.write('\n');
          i++;
        case 't':
          out.write('\t');
          i++;
        case 'r':
          out.write('\r');
          i++;
        case 'u':
          if (i + 1 < src.length && src[i + 1] == '{') {
            final close = src.indexOf('}', i);
            out.writeCharCode(
              int.parse(src.substring(i + 2, close), radix: 16),
            );
            i = close + 1;
          } else {
            out.writeCharCode(
              int.parse(src.substring(i + 1, i + 5), radix: 16),
            );
            i += 5;
          }
        case 'x':
          out.writeCharCode(int.parse(src.substring(i + 1, i + 3), radix: 16));
          i += 3;
        default:
          out.write(n);
          i++;
      }
      continue;
    }
    if (!triple && c == '\n') break;
    out.write(c);
    i++;
  }
  return (out.toString(), i);
}

/// Whitespace and comments, which may sit between `tr(` and its literal.
int _skipTrivia(String src, int i) {
  while (i < src.length) {
    if (src[i] == ' ' || src[i] == '\t' || src[i] == '\n' || src[i] == '\r') {
      i++;
    } else if (src.startsWith('//', i)) {
      final j = src.indexOf('\n', i);
      i = j < 0 ? src.length : j + 1;
    } else if (src.startsWith('/*', i)) {
      final j = src.indexOf('*/', i);
      i = j < 0 ? src.length : j + 2;
    } else {
      break;
    }
  }
  return i;
}

/// The literal of a `tr(...)`/`trf(...)` call whose argument list opens at [i]:
/// adjacent string parts are one literal, as the compiler joins them.
String? _literalAt(String src, int i) {
  final parts = <String>[];
  while (true) {
    i = _skipTrivia(src, i);
    if (i >= src.length) break;
    final startsRaw =
        src[i] == 'r' &&
        i + 1 < src.length &&
        (src[i + 1] == "'" || src[i + 1] == '"');
    if (!startsRaw && src[i] != "'" && src[i] != '"') break;
    final got = _stringAt(src, i);
    if (got == null) break;
    parts.add(got.$1);
    i = got.$2;
  }
  return parts.isEmpty ? null : parts.join();
}

/// A key with everything that does not reach the reader taken out.
///
/// Two strings that print the same thing are one key: the bidi marks are
/// invisible, a non-breaking space is a space, and the source writes the same
/// sentence across two lines with different indentation. Comparing the raw text
/// counted a key that is in the dictionary as missing - twice: the list of
/// fourteen and the list of six.
String _norm(String s) => s
    .replaceAll('\u200E', '')
    .replaceAll('\u200F', '')
    .replaceAll('\u00A0', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

void main() {
  // No project and no widgets: this test reads source files and the
  // dictionary. It used to install the full project in `setUp` - a building, a
  // survey, the loads, the footings - for a scan that never looks at any of
  // them, and that setUp is where the test sat for a hundred seconds and died
  // without reaching its assertion.
  test('every literal a screen translates is in the dictionary', () {
    final files =
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .where((f) => !f.path.endsWith('l10n.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    var calls = 0;
    var dynamic = 0;
    final seen = <String>{};
    final have = translations.keys.map(_norm).toSet();
    final missing = <String, List<String>>{};

    for (final f in files) {
      final src = f.readAsStringSync();
      for (final m in RegExp(r'\b(tr|trf)\s*\(').allMatches(src)) {
        final before = m.start == 0 ? ' ' : src[m.start - 1];
        if (RegExp(r'[A-Za-z0-9_.]').hasMatch(before)) continue;
        calls++;
        final lit = _literalAt(src, m.end);
        if (lit == null) {
          dynamic++;
          continue;
        }
        seen.add(lit);
        if (have.contains(_norm(lit))) continue;
        // The line number is worked out only for a literal that is missing.
        // Counting the newlines in the text before the call, for every call,
        // is quadratic in the size of the file: the test spent a hundred and
        // five seconds in this loop and never reached the assertion, and a
        // guard that does not finish protects nothing.
        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        missing.putIfAbsent(lit, () => []).add('${f.path}:$line');
      }
    }

    final sites = missing.values.fold<int>(0, (n, v) => n + v.length);
    final rows = missing.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    // ignore: avoid_print
    print(
      'tr() literals: $calls calls, ${seen.length} distinct, '
      '${missing.length} distinct with no Arabic entry at $sites call sites, '
      '$dynamic dynamic (not literals, cannot be keyed)',
    );
    for (final e in rows.take(40)) {
      final text = e.key.length > 70 ? '${e.key.substring(0, 70)}...' : e.key;
      // ignore: avoid_print
      print('  ${e.value.first}  "$text"');
    }
    expect(
      missing.keys,
      isEmpty,
      reason:
          '${missing.length} literals have no Arabic entry:\n'
          '${rows.map((e) => '${e.value.first}  ${e.key}').join('\n')}',
    );
  });

  // The header a screen hands the scaffold is not a `tr()` call site: the
  // scaffold translates it, so the literal is a key that no scan of `tr(`
  // would ever see. Two screens were shipping an English subtitle over an
  // Arabic body for exactly that reason.
  test('every header literal a screen hands the scaffold is in the dictionary',
      () {
    final files =
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .where((f) => !f.path.endsWith('l10n.dart'))
            // The top bar of a screen, and the guide registry that feeds it.
            // A PDF and a shop drawing carry a title block of their own: those
            // are printed sheets, not the app's header, and they are not this
            // test's business.
            .where(
              (f) =>
                  f.path.endsWith('_screen.dart') ||
                  f.path.endsWith('guide_registry.dart'),
            )
            .toList();
    final missing = <String, String>{};
    final rx = RegExp(
      r"(?:title|subtitle|stateHint|stateWord):\s*'((?:[^'\\\n]|\\.)*)'",
    );
    for (final f in files) {
      final src = f.readAsStringSync();
      for (final m in rx.allMatches(src)) {
        final key = m.group(1)!.replaceAll(r"\'", "'");
        if (RegExp(r'[\u0600-\u06FF]').hasMatch(key)) continue;
        if (key.contains(r'$')) continue;
        if (translations.keys.map(_norm).contains(_norm(key))) continue;
        missing.putIfAbsent(key, () => f.path);
      }
    }
    expect(
      missing.keys,
      isEmpty,
      reason:
          '${missing.length} header literals have no Arabic entry:\n'
          '${missing.entries.map((e) => '${e.value}  ${e.key}').join('\n')}',
    );
  });
}
