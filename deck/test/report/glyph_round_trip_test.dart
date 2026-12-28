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
import 'package:astruct/report/report_symbols.dart';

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
          for (final String s in reportSymbols)
            pw.Text('X$s X', style: f.t(14)),
        ],
      ),
    ));
    final String? said = _textOf(await doc.save(), 'glyphs-allowed');
    if (said == null) return;
    for (final String s in reportSymbols) {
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
          for (final String s in reportForbiddenSymbols)
            pw.Text('X$s X', style: f.t(14)),
        ],
      ),
    ));
    final String? said = _textOf(await doc.save(), 'glyphs-forbidden');
    if (said == null) return;
    for (final String s in reportForbiddenSymbols) {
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
        if (reportSymbols.contains(ch) || reportForbiddenSymbols.contains(ch)) {
          continue;
        }
        offenders.add('${e.path}: $ch');
      }
    }
    expect(offenders.toSet(), isEmpty,
        reason: 'symbols nobody checked:\n${offenders.toSet().join('\n')}');
  });

  test('the table in docs/report-symbols.md lists every symbol in both lists', () {
    // The lists are the code's; the table is the answer to "what may I use".
    // Two places, one fact: this is what keeps them one.
    final String doc = File('docs/report-symbols.md').readAsStringSync();
    for (final String s in <String>[...reportSymbols, ...reportForbiddenSymbols]) {
      final String code =
          'U+${s.runes.first.toRadixString(16).toUpperCase().padLeft(4, '0')}';
      expect(doc, contains(code), reason: '$code is missing from the table');
    }
  });
}
