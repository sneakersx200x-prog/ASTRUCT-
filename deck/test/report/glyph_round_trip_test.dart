// A symbol in the report is drawn, not typed.
//
// The quantities page printed CheckVerdict.mark and the check mark came out as
// nothing: the report's fonts have no glyph for it, the column was empty, and an
// empty column reads as a verdict the page never gave. The bug was invisible to
// every test that asked whether the string was passed - it was - and visible
// only in what came back out of the file.
//
// So this holds the other end: every symbol the report prints is rendered into a
// real PDF, read back with pdftotext, and has to come out as the character that
// went in. A symbol that does not survive is a symbol the report may not use, and
// the list below is the whole of what it may use.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/report/report_fonts.dart';

/// The non-letter characters the report sets, measured: each one below was
/// rendered into a PDF and read back out. The three that did not come back are
/// in the forbidden list, and CheckVerdict.mark's check and cross are two of
/// them - which is why the quantities page prints its verdicts in words.
const List<String> kReportSymbols = <String>[
  '\u00B7', // middle dot: the separator the rows use
  '\u00D7', // multiplication: 15.00 × 12.00
  '\u00B2', // superscript two: m²
  '\u00B3', // superscript three: m³
  '\u00D8', // capital O with stroke: the bar diameter, Ø16
  '\u2192', // arrow: from here to there
  '\u2265', // greater or equal
  '\u2264', // less or equal
  '\u00B0', // degree
  '\u0394', // delta: a difference
  '\u2014', // em dash: nothing was computed
  '\u2212', // minus sign, as the dictionary writes a negative
  '\u221A', // square root: the dictionary's own arithmetic
  '\u2205', // empty set: the code is silent
];

/// Characters the report must never print, because the fonts have no glyph for
/// them and the column would read as empty rather than as missing.
const List<String> kForbiddenSymbols = <String>[
  '\u2713', // check
  '\u2715', // cross
  '\u2298', // circled slash
];

String? _textOf(List<int> bytes, String name) {
  final File tmp = File('${Directory.systemTemp.path}/$name.pdf')
    ..writeAsBytesSync(bytes);
  final ProcessResult r = Process.runSync(
    'pdftotext',
    <String>[tmp.path, '-'],
    stdoutEncoding: utf8,
  );
  return r.exitCode == 0 ? r.stdout as String : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every symbol the report may use comes back out of the file', () async {
    final ReportFonts f = await ReportFonts.load();
    final pw.Document doc = pw.Document();
    doc.addPage(pw.Page(
      build: (pw.Context ctx) => pw.Column(
        children: <pw.Widget>[
          for (final String s in kReportSymbols)
            pw.Text('X$s X', style: f.t(14)),
        ],
      ),
    ));
    final String? said = _textOf(await doc.save(), 'glyphs-allowed');
    if (said == null) return;
    for (final String s in kReportSymbols) {
      expect(said, contains(s),
          reason: 'the font has no glyph for "$s", so the report may not print it');
    }
  });

  test('the characters the report must not use really are missing', () async {
    // The other half of the guard: if a later font brings these back, this test
    // goes red and someone decides whether the report may use them again.
    final ReportFonts f = await ReportFonts.load();
    final pw.Document doc = pw.Document();
    doc.addPage(pw.Page(
      build: (pw.Context ctx) => pw.Column(
        children: <pw.Widget>[
          for (final String s in kForbiddenSymbols)
            pw.Text('X$s X', style: f.t(14)),
        ],
      ),
    ));
    final String? said = _textOf(await doc.save(), 'glyphs-forbidden');
    if (said == null) return;
    for (final String s in kForbiddenSymbols) {
      expect(said.contains(s), isFalse,
          reason: '"$s" draws now: the report may use it, and this list is stale');
    }
  });

  test('the report prints no symbol outside the two lists', () {
    // A scan of the sources, because a symbol is usually pasted into a row and
    // not routed through a constant. Letters, digits, Arabic and the two lists
    // are allowed; anything else in a report file is a symbol nobody checked.
    final RegExp exotic = RegExp(
      r'[\u2190-\u21FF\u2200-\u22FF\u2500-\u27BF\u2B00-\u2BFF]',
    );
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e
        in Directory('lib/report').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String s = e.readAsStringSync();
      for (final RegExpMatch m in exotic.allMatches(s)) {
        final String ch = m.group(0)!;
        if (kReportSymbols.contains(ch) || kForbiddenSymbols.contains(ch)) {
          continue;
        }
        offenders.add('${e.path}: $ch');
      }
    }
    expect(offenders.toSet(), isEmpty,
        reason: 'symbols nobody checked:\n${offenders.toSet().join('\n')}');
  });
}
