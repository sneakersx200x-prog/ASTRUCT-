// Every character the report can print, measured against the fonts themselves.
//
// A glyph a font does not carry draws as nothing, and nothing in a column reads
// as a verdict the sheet never gave. The old guard rendered a list of symbols
// into a PDF and read them back with `pdftotext`; that measures the symbols
// somebody remembered to put on the list. This measures the font's own cmap
// against every character in the strings of the code the report prints from, so
// a page added tomorrow is covered without anyone remembering to add it.
//
// The characters the fonts do not carry are a known list, written in
// `docs/report-fonts.md`. The test reads that file and holds the two together:
// a character that stops being covered fails the test, and one that starts being
// covered fails it too, because a list nobody updates is a list that lies.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show TtfParser;

/// The faces the document writer sets every sheet in, in the order a style
/// names them. A character is printed when any one of them carries it.
const List<String> _faces = <String>[
  'assets/fonts/Manrope-w400.ttf',
  'assets/fonts/Manrope-w700.ttf',
  'assets/fonts/NotoSansArabic-Regular.ttf',
];

/// The code the report prints from: the report itself, and the engine and
/// dictionary strings it reads its words out of.
const List<String> _trees = <String>[
  'lib/report',
  'lib/engine/design',
  'lib/engine/results',
  'lib/engine/input',
  'lib/l10n',
];

/// The characters inside string literals, comments excluded: a comment is read
/// by people and never reaches a page, so a symbol in one is not a claim about
/// the fonts.
///
/// Scanned by hand rather than by a pattern, because the pattern has to carry
/// every quote the code does and the delimiters then fight each other. The
/// scanner knows the three quote forms, the backslash, and the two comment
/// markers; that is the whole of Dart's string syntax.
Set<int> _charsInStrings(String source) {
  final Set<int> out = <int>{};
  final List<int> r = source.runes.toList();
  int i = 0;
  String? quote; // the quote that opened the literal: ', ", ''' or """
  while (i < r.length) {
    final int c = r[i];
    if (quote == null) {
      if (c == 0x2F && i + 1 < r.length && r[i + 1] == 0x2F) {
        while (i < r.length && r[i] != 0x0A) {
          i++;
        }
        continue;
      }
      if (c == 0x2F && i + 1 < r.length && r[i + 1] == 0x2A) {
        i += 2;
        while (i + 1 < r.length && !(r[i] == 0x2A && r[i + 1] == 0x2F)) {
          i++;
        }
        i += 2;
        continue;
      }
      if (c == 0x27 || c == 0x22) {
        final String three = String.fromCharCodes(r, i, (i + 3).clamp(0, r.length));
        final String one = String.fromCharCode(c);
        quote = three == one * 3 ? one * 3 : one;
        i += quote.length;
        continue;
      }
      i++;
      continue;
    }
    // Inside a literal.
    if (c == 0x5C) {
      i += 2; // the escape and what it escapes: both ASCII
      continue;
    }
    final String head = String.fromCharCodes(
        r, i, (i + quote.length).clamp(0, r.length));
    if (head == quote) {
      final int q = quote.length;
      quote = null;
      i += q;
      continue;
    }
    // Format characters are not glyphs: a bidi isolate or a zero-width space
    // sets direction and draws nothing on purpose.
    final bool format = (c >= 0x200B && c <= 0x200F) ||
        (c >= 0x2060 && c <= 0x206F) ||
        c == 0xFEFF;
    if (c >= 0x20 && !format) out.add(c);
    i++;
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every character the report can print is carried by a font', () {
    final List<TtfParser> fonts = <TtfParser>[
      for (final String f in _faces)
        TtfParser(ByteData.sublistView(File(f).readAsBytesSync())),
    ];
    bool carried(int r) =>
        fonts.any((TtfParser t) => t.charToGlyphIndexMap.containsKey(r));

    final Set<int> used = <int>{};
    for (final String tree in _trees) {
      for (final FileSystemEntity e in Directory(tree).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        if (e.path.endsWith('.orig')) continue;
        used.addAll(_charsInStrings(e.readAsStringSync()));
      }
    }
    final List<int> missing = used.where((int r) => !carried(r)).toList()
      ..sort();
    // The list the fonts cannot set is a known list, written in the file the
    // person about to paste a symbol reads. The test holds the two together in
    // both directions: a character that stops being carried fails here, and one
    // that starts being carried fails too, because then the file is wrong.
    final String doc = File('docs/report-fonts.md').readAsStringSync();
    final String tail = doc.substring(doc.indexOf('## Not carried'));
    final Set<int> documented = <int>{
      for (final RegExpMatch m in RegExp(r'U\+([0-9A-F]{4,6})').allMatches(tail))
        int.parse(m.group(1)!, radix: 16),
    };
    expect(
      missing.toSet(),
      documented,
      reason: 'measured '
          'U+${missing.map((int r) => r.toRadixString(16).toUpperCase()).join(' U+')}',
    );
  });
}
