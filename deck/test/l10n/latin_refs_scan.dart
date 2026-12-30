// The rule behind `tool/arabic_latin_refs.py`, in Dart so a test can hold it.
//
// A Latin reference inside an Arabic string, with no isolate mark, is a
// reference that can read wrong on screen: the digits and hyphens are
// direction-neutral and keep the paragraph's order, and the Latin letters are
// what jump. The tool prints the list; this file answers the same question for
// the guard, and the two are kept to one rule deliberately:
//
//   an Arabic string carrying a Latin reference, with no U+2066..U+2069.
//
// A Latin reference is a word of two letters or more, or a letter touching a
// digit or a full stop. A clause number with its hyphens is not one.
//
// Three exclusions: a comment (read in an editor that lays itself out), a Dart
// interpolation (`${ltrRefs(x)}` is code, and the isolation is inside the
// call), and a bilingual label split by a pipe (`داخلي | interior` is two
// segments read whole). A string counts as Arabic when Arabic letters are at
// least 40% of its letters.
import 'dart:io';

final RegExp _arabic = RegExp(r'[\u0621-\u064A]');
final RegExp _latin = RegExp(r'[A-Za-z]');
final RegExp _isolate = RegExp(r'[\u2066-\u2069]|\\u206[6-9]');
final RegExp _latinWord = RegExp(r'[A-Za-z]{2,}');
final RegExp _letterRef =
    RegExp(r'(?:[A-Za-z]\.?\s?\d|\d\s?[A-Za-z]|[A-Za-z][\d\s\-–]*\d|\d[\d\s\-–]*[A-Za-z])');
final RegExp _interpolation = RegExp(r'\$\{[^}]*\}|\$[A-Za-z_][A-Za-z0-9_]*');
final RegExp _literal = RegExp(
  r"'((?:[^'\\]|\\.)*)'" r'|"((?:[^"\\]|\\.)*)"',
);

class LatinRef {
  const LatinRef(this.file, this.line, this.text);
  final String file;
  final int line;
  final String text;

  /// What the baseline holds: the file and the string, not the line. A line
  /// number moves when anything above it is edited, and a baseline that moves
  /// with unrelated edits is a baseline nobody keeps true.
  String get key => '$file\t$text';
}

bool _isArabic(String body) {
  final int ar = _arabic.allMatches(body).length;
  final int la = _latin.allMatches(body).length;
  if (ar + la == 0) return false;
  return ar / (ar + la) >= 0.40;
}

bool _isBilingualPair(String body) {
  final int bar = body.indexOf('|');
  if (bar < 0) return false;
  final String left = body.substring(0, bar);
  final String right = body.substring(bar + 1);
  final String leftCode = left.replaceAll(_interpolation, '');
  final bool leftAr = _arabic.hasMatch(left);
  final bool leftLa = _latin.hasMatch(leftCode);
  final bool rightAr = _arabic.hasMatch(right);
  final bool rightLa = _latin.hasMatch(right);
  return (leftAr && !leftLa && rightLa && !rightAr) ||
      (rightAr && !rightLa && leftLa && !leftAr);
}

bool _isReference(String body) =>
    _latinWord.hasMatch(body) || _letterRef.hasMatch(body);

/// Every hit under [root] (a `lib/` directory), in file order.
List<LatinRef> scanLatinRefs(Directory root) {
  final List<LatinRef> hits = <LatinRef>[];
  final List<File> files = root
      .listSync(recursive: true)
      .whereType<File>()
      .where((File f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((File a, File b) => a.path.compareTo(b.path));
  for (final File f in files) {
    final List<String> lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final String line = lines[i];
      if (line.trimLeft().startsWith('//')) continue;
      for (final RegExpMatch m in _literal.allMatches(line)) {
        final String body = m.group(1) ?? m.group(2) ?? '';
        if (body.isEmpty || !_isArabic(body)) continue;
        if (_isolate.hasMatch(body)) continue;
        if (_isBilingualPair(body)) continue;
        if (!_isReference(body.replaceAll(_interpolation, ''))) continue;
        hits.add(LatinRef(f.path, i + 1, body));
      }
    }
  }
  return hits;
}
