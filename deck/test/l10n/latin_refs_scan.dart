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

/// The spans that are isolated, whether the marks are typed or escaped.
///
/// A span, not a mark: the guard below asks whether each reference sits inside
/// one of these. `hasMatch` on the whole string answered a different question -
/// "does this string hold an isolate anywhere" - and passed a sentence with ten
/// references and one isolate over one of them.
/// The string with every isolated span blanked out, nesting and all.
///
/// The rule was a regular expression: `[\u2066\u2068][^\u2069]*[\u2069]`, and
/// an escaped twin beside it. A span that holds another span cannot be matched
/// that way - the inner opening mark is allowed, the inner closing mark ends the
/// outer match - so the outer span is consumed in pieces and whatever sits
/// between the last inner end and the outer end is read as bare.
///
/// Measured, not argued: with the expression, six strings in `seismic_engine`
/// read as unisolated; with this counter, two. The eleven in `walls_engine` were
/// the same shape and were "fixed" by removing marks they already had.
///
/// A depth counter is the whole rule: an opening mark goes in, a closing mark
/// comes out, and what was inside is replaced with a space so a reference that
/// sat in it cannot be matched.
String stripIsolated(String body) {
  final StringBuffer out = StringBuffer();
  int depth = 0;
  for (int i = 0; i < body.length; i++) {
    final String ch = body[i];
    // The escaped spelling of the same marks, six characters each.
    final bool openEscaped = ch == r'\' &&
        i + 5 < body.length &&
        body.startsWith(r'\u206', i) &&
        (body[i + 5] == '6' || body[i + 5] == '8');
    final bool closeEscaped = ch == r'\' &&
        i + 5 < body.length &&
        body.startsWith(r'\u206', i) &&
        body[i + 5] == '9';
    if (ch == '\u2066' || ch == '\u2068' || openEscaped) {
      depth++;
      if (openEscaped) i += 5;
      continue;
    }
    if (ch == '\u2069' || closeEscaped) {
      if (depth > 0) depth--;
      if (closeEscaped) i += 5;
      continue;
    }
    out.write(depth > 0 ? ' ' : ch);
  }
  return out.toString();
}
final RegExp _latinWord = RegExp(r'[A-Za-z]{2,}');
final RegExp _letterRef =
    RegExp(r'(?:[A-Za-z]\.?\s?\d|\d\s?[A-Za-z]|[A-Za-z][\d\s\-–]*\d|\d[\d\s\-–]*[A-Za-z])');
final RegExp _interpolation = RegExp(r'\$\{[^}]*\}|\$[A-Za-z_][A-Za-z0-9_]*');

/// An interpolation that opens in one literal and closes in another. A long
/// sentence written as adjacent literals splits it, and everything after the
/// `$` is code, not text.
final RegExp _openInterpolation = RegExp(r'\$\{[^}]*$');
final RegExp _entryLine = RegExp(r"^\s*'(?:[^'\\]|\\.)*':\s*'");
final RegExp _literal = RegExp(
  r"'((?:[^'\\]|\\.)*)'" r'|"((?:[^"\\]|\\.)*)"',
);

class LatinRef {
  const LatinRef(this.file, this.line, this.text, {this.continuation = false});
  final String file;
  final int line;
  final String text;

  /// True when the hit sits on a line that is not a dictionary entry of its
  /// own - the second and later lines of a value written as adjacent string
  /// literals. The first pass over the dictionary walked the `'key': 'value',`
  /// shape only and 106 of 134 hits went straight through it: this flag is
  /// how the guard sees the class that was invisible.
  final bool continuation;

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
        if (_isBilingualPair(body)) continue;
        // What is left once the isolated spans and the code are taken out is
        // the Latin the reader sees with no mark around it, and that is the
        // whole question. Naming symbols in a list answered a different one:
        // it asked whether a run is a symbol, so a new symbol had to be added
        // by hand, and `PDF` - neither a symbol nor a clause number - fell
        // into the same bucket as `p.6-44`.
        final String bare = stripIsolated(body)
            .replaceAll(_openInterpolation, '')
            .replaceAll(_interpolation, '');
        if (!_isReference(bare)) continue;
        hits.add(LatinRef(f.path, i + 1, body,
            continuation: !_entryLine.hasMatch(line)));
      }
    }
  }
  return hits;
}
