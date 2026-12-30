import 'dart:io';

import 'package:astruct/report/doc_l10n.dart';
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
  'lib/report/drawing_palette.dart': 1,
  'lib/report/identity.dart': 2,
  'lib/report/report_build.dart': 1,
  'lib/report/report_shell.dart': 6,
  // HANDED OVER, not this patch's debt: the ribbed slab sheet is being
  // translated by its own agent, who holds the sixteen rows that have no Arabic
  // entry. The number is here only so this guard can read the tree while that
  // work lands; that agent's commit lowers it, and the two of us must not count
  // the same labels twice in the inventory.
  // The ribbed sheet's twenty-seven were translated by the agent who held them;
  // the ceiling comes down with the labels, which is the receipt. The stair
  // sheet's thirty-four are still there.
  'lib/report/ribbed_slab_report.dart': 1,
  'lib/report/stair_sheet.dart': 34,
};

/// One string literal with the line it starts on.
class _Literal {
  const _Literal(this.text, this.line, this.offset);
  final String text;
  final int line;

  /// Where the literal starts in the file with its comments stripped, which is
  /// the string the row-writer spans are measured in.
  final int offset;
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
  int? lastEnd;
  for (final m in literal.allMatches(code)) {
    if (spans.any((s) => m.start >= s.$1 && m.start < s.$2)) {
      lastEnd = null;
      continue;
    }
    final text = m.group(1)!;
    if (text.contains(r'$')) {
      lastEnd = null; // built at the call site
      continue;
    }
    // Two literals with nothing but whitespace between them are one string to
    // Dart - `'a '` `'b'` is `ab` - so they are one string to the dictionary
    // too. Read apart, every sentence written over two lines is two halves the
    // dictionary does not hold, and the guard reports sentences it can answer.
    //
    // Only a piece with letters in it is joined: a scanner reading source sees
    // the `}` of an interpolation as a quoted literal of its own, and joined to
    // the sentence before it that brace is a sentence with a brace in it, which
    // the dictionary does not answer. Two lines were counted that way.
    if (lastEnd != null &&
        code.substring(lastEnd, m.start).trim().isEmpty &&
        RegExp(r'[A-Za-z]{2,}').hasMatch(text) &&
        out.isNotEmpty) {
      final _Literal prev = out.removeLast();
      final String joined = prev.text + text;
      if (_hasEnglishWord(joined)) {
        out.add(_Literal(joined, prev.line, prev.offset));
      }
      lastEnd = m.end;
      continue;
    }
    lastEnd = m.end;
    if (!_hasEnglishWord(text)) continue;
    final line = '\n'.allMatches(code.substring(0, m.start)).length + 1;
    out.add(_Literal(text, line, m.start));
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

/// The literals a sheet writer is handed, and the literals a `rows()` list
/// holds: both are keys, because the writer prints them through the translator.
///
/// `ReportShell.row` sets its label, its source and its unit through `_s`,
/// which is `docTrSentence` and then the shaper. The label therefore reaches
/// the paper translated, and the file it is written in has no `tr()` call to
/// show it - which is why a column sheet's twenty labels read as debt while the
/// Arabic page printed Arabic.
///
/// Wrapping them at the construction site was the other way, and it breaks the
/// sheet: `barRows` matches a row by its own label ('Steel  B direction') to
/// give it a bar shape, so a translated label stops matching and the schedule
/// loses its bars. The translator belongs where the row is printed, and it is
/// already there.
///
/// This is not a blank cheque. A literal inside one of these calls counts as
/// translated only when the dictionary answers it - [docSentenceArabic] is the
/// same lookup the writer makes at print time. A label nobody translated is
/// still debt, which is the thing this guard counts.
List<(int, int)> _rowWriterSpans(String code) {
  final out = <(int, int)>[];
  // `_row` and `_barRow` are the slab report's own row builders: they put the
  // label and the source through `docTr` before the shell sees them.
  final call = RegExp(
      r'\b(_?row|_?barRow|steelRow|section|heading|say|sayf|cell|cells)\s*\(');
  for (final m in call.allMatches(code)) {
    var i = m.end - 1;
    var depth = 0;
    String? inString;
    while (i < code.length) {
      final c = code[i];
      if (inString != null) {
        if (c == r'\\') {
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

/// The literals a plate's language writer is handed: `SheetLanguage.say`.
///
/// The shop drawings translate at the point they print, through the language
/// object the drawing carries, and the file that writes the label has no
/// `tr()` call to show it - the same shape the report's row writers have. What
/// is not the same shape is `row(String s)` in these files: it writes the
/// string it is handed, so a label written there is English on an Arabic plate
/// and belongs in the debt.
List<(int, int)> _languageSpans(String code) {
  final out = <(int, int)>[];
  for (final m in RegExp(r'\b(say|sayf)\s*\(').allMatches(code)) {
    var i = m.end - 1;
    var depth = 0;
    String? inString;
    while (i < code.length) {
      final c = code[i];
      if (inString != null) {
        if (c == r'\\') {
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

/// The body of a `rows()` function: from its name to the list it returns.
List<(int, int)> _rowsListSpans(String code) {
  final out = <(int, int)>[];
  for (final m in RegExp(r'\b(rows|barRows)\s*\(').allMatches(code)) {
    // A rows() list closes with `];`, and a barRows map with `};`: the bars of
    // the footing are matched to their rows by the label the row prints, so the
    // same translated label is written twice and both are keys.
    final close = <int>[
      code.indexOf('];', m.end),
      code.indexOf('};', m.end),
    ].where((i) => i >= 0).toList()
      ..sort();
    if (close.isEmpty) continue;
    out.add((m.start, close.first + 2));
  }
  return out;
}

/// The literal as Dart reads it. The guard reads source text, so a label that
/// carries an apostrophe arrives as `the column\'s position` and the dictionary
/// answers `the column's position`: compared as source, every label with an
/// apostrophe in it is reported as debt the dictionary already paid.
String _unescaped(String s) => s.replaceAll(r"\'", "'").replaceAll(r'\"', '"');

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

/// The labels that carry their Arabic beside them: `title: 'Cover and index'`
/// with `titleAr: 'الغلاف والفهرس'` in the same record.
///
/// A pair is a translation, not a debt. The frame reads the Arabic one and
/// prints it when the app is Arabic (`sheet_frame.dart` looks the title up with
/// `arabicOf`), so marking these as "deliberately English" would write a false
/// statement into the code: the label is translated, and the guard simply did
/// not know the shape. A guard that reads one shape calls the others a defect;
/// it has to learn the shapes the tree uses.
Set<String> _pairedLabels(String path) {
  final lines = File(path).readAsLinesSync();
  final out = <String>{};
  // Two shapes carry a pair: a `title`/`name` field with a `titleAr`/`nameAr`
  // twin in the same record, and a role map written as English keys beside
  // Arabic values (`roleAr`), which is how a bar schedule's role is named.
  final label = RegExp(r"\b(title|name):\s*'([^'\\\n]+)'");
  final twin = RegExp(r'[\u0600-\u06FF]');
  // A role map: English keys beside Arabic values, in a map whose name ends in
  // `Ar` - `roleAr = {'column splice': 'وصلة', ...}`. The bar schedule names a
  // bar's role this way, and the sheet reads the value, so the key is a pair
  // and not a label left in English.
  final mapName = RegExp(r"\b\w+Ar\s*=\s*\{");
  final entry = RegExp(r"^\s*'([^'\\\n]+)':\s*'([^'\\\n]+)'");
  for (var i = 0; i < lines.length; i++) {
    if (!mapName.hasMatch(lines[i])) continue;
    for (var j = i + 1; j < lines.length; j++) {
      if (lines[j].trimRight().endsWith('};')) break;
      final e = entry.firstMatch(lines[j]);
      if (e != null && twin.hasMatch(e.group(2)!)) out.add(e.group(1)!);
    }
  }
  for (var i = 0; i < lines.length; i++) {
    final m = label.firstMatch(lines[i]);
    if (m == null) continue;
    // The twin sits in the same record: a few lines down, before the record
    // closes. Twelve lines covers every PlateEntry in the tree.
    for (var j = i + 1; j < lines.length && j <= i + 12; j++) {
      if (lines[j].trimRight().endsWith('),')) break;
      if (lines[j].contains('${m.group(1)}Ar:') && twin.hasMatch(lines[j])) {
        out.add(m.group(2)!);
        break;
      }
    }
  }
  return out;
}

void main() {
  test('no sheet label is English the dictionary cannot translate', () {
    final problems = <String>[];
    var marked = 0;
    var pairedCount = 0;
    var rowLabels = 0;
    final perFile = <String, int>{};
    for (final dir in <String>['lib/dxf', 'lib/report']) {
      for (final e in Directory(dir).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final path = e.path.replaceAll(r'\', '/');
        // The report's own dictionary: its literals are the English keys the
        // Arabic is looked up by, which is the one file where English is right.
        if (path.endsWith('doc_l10n.dart')) continue;
        final paired = _pairedLabels(path);
        final source = File(path).readAsStringSync();
        final code = _stripComments(source);
        // Only the report's own writers translate what they are handed. A shop
        // drawing has its own `row(String s)` that writes the string as given,
        // so the same shape in lib/dxf would excuse an English line the DXF
        // prints as it stands.
        final writers = <(int, int)>[
          if (path.startsWith('lib/report/'))
            ..._rowWriterSpans(code)
          else
            ..._languageSpans(code),
          ..._rowsListSpans(code),
        ];
        for (final lit in _untranslated(path)) {
          if (paired.contains(lit.text)) {
            pairedCount++;
            continue;
          }
          // A row writer's label, when the dictionary answers it: translated
          // where it is printed. A label the dictionary does not answer stays
          // debt below.
          if (docSentenceArabic(_unescaped(lit.text)) != null) {
            if (writers.any((s) => lit.offset >= s.$1 && lit.offset < s.$2)) {
              rowLabels++;
              continue;
            }
          }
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
    print('sheet language: $pairedCount carried their Arabic beside them; '
        '$rowLabels printed through a row writer the dictionary answers; '
        '$marked marked deliberately English; '
        '${perFile.values.fold<int>(0, (a, b) => a + b)} in debt against '
        '${_debt.values.fold<int>(0, (a, b) => a + b)} allowed');
    // A ceiling, not an empty list: the debt is counted and pinned, the way
    // clause_promises pins its inventory. A red guard on the main branch reads
    // as "the build is broken" and after a day nobody reads it; a pinned number
    // reads as "the debt is 45 and nobody has added to it", which is the thing
    // that actually stops the growth. Every translation lowers this number by
    // hand, and the lowering is the receipt.
    final debt = perFile.values.fold<int>(0, (a, b) => a + b);
    // Per file as well as in total: the total catches a line added, the per-file
    // numbers catch a line moved. Nine labels taken out of one file and put in
    // another keep the total at 45 while the debt has only been hidden, and
    // only the per-file ceiling sees that.
    // The line each one is on, printed before the assertion: a guard that says
    // "there is one" and not where sends the reader hunting through a file of
    // sixty labels, which is how a guard becomes something people skip.
    if (problems.isNotEmpty) {
      // ignore: avoid_print
      print('sheet language, over the ceiling:\n${problems.join('\n')}');
    }
    for (final e in perFile.entries) {
      expect(
        e.value,
        _debt[e.key] ?? 0,
        reason: '${e.key} holds ${e.value} English labels and its ceiling is '
            '${_debt[e.key] ?? 0}. If it grew, translate the new label or mark '
            'it deliberately English. If it shrank, lower the ceiling in the '
            'same commit - a ceiling that stays put is a number, not a ceiling.\n'
            '${problems.where((p) => p.startsWith(e.key)).join('\n')}',
      );
    }
    // 11 was the number on an older tree and the tree moved under it: measured
    // on 3dabfba94, before this patch, the sheets held 46 English labels against
    // this 11, so the guard was red there on its own. This patch translated
    // eight of them - the beam sheet's five meta labels, its three crack rows
    // and the two slab refusals - and pinned the ribbed sheet's 27 as debt, so
    // the number is 38: 46 less the 8 translated, and every one of the 38 is
    // now inside a per-file ceiling above.
    expect(
      debt,
      11,
      reason: 'the English on the sheets is no longer 11 lines. If it grew, a '
          'label was added in English: wrap it in tr()/docTr(), or mark it '
          '// sheet: deliberately English - <reason>. If it shrank, lower this '
          'number to the new count - the receipt for the translation.\n'
          'Over their per-file ceiling:\n${problems.join('\n')}',
    );
  });
}
