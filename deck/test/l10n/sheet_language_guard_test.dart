import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The sheets carry no English the dictionary does not know about.
//
// A shop drawing and a PDF report leave the app and are read by a man on a
// site, in the language the app is set to. The dictionary guards in
// test/l10n and test/engine read `tr()` and `trf()` calls, so a literal that
// never reaches them is a sentence no guard can see: `lib/dxf/slab_dxf.dart`
// has no `tr()` call at all, and every label it writes onto a sheet -
// 'Solid slab panel', 'TOP: none required' - is English on an Arabic page.
//
// The rule this holds, decided by the owner of the app: a sheet follows the
// app's language. What stays Latin always is a symbol, not a word - a bar mark
// (Ø12 @ 200), a unit (mm, kN, MPa, Φ), and a clause number (4-46-b). Those
// are the same in every language and translating them would be wrong.
//
// A literal is allowed if it is one of three things:
//   * handed to tr(), trf(), tpl(), docTr() or docTrf() - it is a key;
//   * made only of symbols, units and numbers, with no English word in it;
//   * listed in [_debt] below, which is what the tree holds today and may only
//     shrink, or marked in the source with
//     `// sheet: deliberately English - <reason>`.
//
// The marked ones are counted and printed, so the number of labels chosen to
// stay English is a number somebody can read, not a silence.

/// English words that are symbols on a drawing, not prose: a bar mark, a unit,
/// a grade, a clause number.
const Set<String> _symbols = <String>{
  'mm', 'm', 'kN', 'kNm', 'MPa', 'N', 'mm2', 'mm²', 'c/c', 'Ø', 'Φ', 'fcu',
  'fy', 'ECP', 'As', 'As,min', 'As,max', 'R', 'D', 'T', 'X', 'Y', 'B', 'A',
};

/// The English the tree holds today, file by file, and the ceiling on it.
///
/// Debt, not a target. It may only come down: a line added here is a sheet
/// label nobody translated, and the guard below refuses to let the list grow.
/// The numbers are what the tree held when the guard was written; the shop
/// drawing and the report agents convert them label by label.
const Map<String, int> _debt = <String, int>{
  'lib/dxf/dxf_document.dart': 1,
  'lib/dxf/slab_dxf.dart': 2,
  'lib/report/drawing_palette.dart': 3,
  'lib/report/identity.dart': 2,
  'lib/report/report_build.dart': 1,
  'lib/report/report_shell.dart': 8,
  'lib/report/slab_report.dart': 31,
};

/// One string literal with the line it starts on.
class _Literal {
  const _Literal(this.text, this.line);
  final String text;
  final int line;
}

/// The string literals of one file, with comments removed and the spans of the
/// translation calls excluded.
///
/// Adjacent literals are one string to Dart - `'a' 'b'` is `ab` - so a sentence
/// written over two lines is stitched before it is judged, the same way the
/// dictionary guards stitch theirs.
List<_Literal> _untranslated(String path) {
  final source = File(path).readAsStringSync();
  final code = _stripComments(source);
  final spans = _translationSpans(code);
  final out = <_Literal>[];
  final literal = RegExp(r"'((?:[^'\\\n]|\\.)*)'");
  for (final m in literal.allMatches(code)) {
    if (spans.any((s) => m.start >= s.$1 && m.start < s.$2)) continue;
    final text = m.group(1)!;
    if (text.contains(r'$')) continue; // built at the call site
    if (!_hasEnglishWord(text)) continue;
    final line = '\n'.allMatches(code.substring(0, m.start)).length + 1;
    out.add(_Literal(text, line));
  }
  return out;
}

/// Comments out, so a quoted word in a comment is not read as a literal.
String _stripComments(String src) {
  final b = StringBuffer();
  var i = 0;
  var inBlock = false;
  while (i < src.length) {
    if (inBlock) {
      if (src.startsWith('*/', i)) {
        inBlock = false;
        i += 2;
      } else {
        i++;
      }
      continue;
    }
    if (src.startsWith('/*', i)) {
      inBlock = true;
      i += 2;
      continue;
    }
    if (src.startsWith('//', i)) {
      while (i < src.length && src[i] != '\n') {
        i++;
      }
      continue;
    }
    b.write(src[i]);
    i++;
  }
  return b.toString();
}

/// The character range of every translation call, so its literals are keys.
List<(int, int)> _translationSpans(String code) {
  final out = <(int, int)>[];
  final call = RegExp(r'\b(tr|trf|tpl|docTr|docTrf)\s*\(');
  for (final m in call.allMatches(code)) {
    var i = m.end - 1;
    var depth = 0;
    String? inString;
    while (i < code.length) {
      final c = code[i];
      if (inString != null) {
        if (c == r'\') {
          i += 2;
          continue;
        }
        if (c == inString) inString = null;
        i++;
        continue;
      }
      if (c == "'" || c == '"') {
        inString = c;
        i++;
        continue;
      }
      if (c == '(') depth++;
      if (c == ')') {
        depth--;
        if (depth == 0) break;
      }
      i++;
    }
    out.add((m.start, i));
  }
  return out;
}

/// True when the literal is prose: two runs of letters, at least one of them a
/// word and not a symbol.
bool _hasEnglishWord(String text) {
  if (text.length < 8) return false;
  // A word is a run of letters separated from the next by a space: an import
  // path, a DXF keyword ('BLOCK_RECORD') and a font file name all fail here,
  // and none of them is a sentence a reader sees.
  if (!text.contains(' ')) return false;
  final words = RegExp(r'[A-Za-z]{2,}')
      .allMatches(text)
      .map((m) => m.group(0)!)
      .where((w) => !_symbols.contains(w))
      .toList();
  if (words.length < 2) return false;
  return words.any((w) => w.contains(RegExp(r'[a-z]')));
}

/// True when the line above a literal marks it as deliberately English.
bool _marked(String path, int line) {
  final lines = File(path).readAsLinesSync();
  for (var i = line - 2; i >= 0 && i >= line - 4; i--) {
    if (lines[i].contains('// sheet: deliberately English')) return true;
    if (lines[i].trim().isNotEmpty && !lines[i].trim().startsWith('//')) break;
  }
  return false;
}

void main() {
  test('no sheet label is English the dictionary cannot translate', () {
    final problems = <String>[];
    var marked = 0;
    final perFile = <String, int>{};
    for (final dir in <String>['lib/dxf', 'lib/report']) {
      for (final e in Directory(dir).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final path = e.path.replaceAll(r'\', '/');
        // The report's own dictionary: its literals are the English keys the
        // Arabic is looked up by, which is the one file where English is right.
        if (path.endsWith('doc_l10n.dart')) continue;
        for (final lit in _untranslated(path)) {
          if (_marked(path, lit.line)) {
            marked++;
            continue;
          }
          perFile[path] = (perFile[path] ?? 0) + 1;
          final ceiling = _debt[path] ?? 0;
          if ((perFile[path] ?? 0) > ceiling) {
            problems.add('$path:${lit.line}  ${lit.text}');
          }
        }
      }
    }
    // Printed, not asserted: how many labels were chosen to stay English, and
    // how much debt is left, is what a reader needs to decide whether to pay it.
    // ignore: avoid_print
    print('sheet language: $marked marked deliberately English; '
        '${perFile.values.fold<int>(0, (a, b) => a + b)} in debt against '
        '${_debt.values.fold<int>(0, (a, b) => a + b)} allowed');
    expect(
      problems,
      isEmpty,
      reason: 'English on a sheet, in a file that is over its debt:\n'
          '${problems.join('\n')}\n'
          'Wrap it in tr()/docTr(), or mark it: '
          '// sheet: deliberately English - <reason>',
    );
  });
}
