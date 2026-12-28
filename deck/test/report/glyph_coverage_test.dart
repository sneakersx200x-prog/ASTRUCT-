// Every character the report writes is a character a bundled face can draw.
//
// The check mark was the first one caught: the verdict column printed `✓` and
// the three faces the PDF loads carry no glyph for U+2713, so the mark drew as
// nothing on a page he signs. A mark that draws as nothing is a column that
// says nothing while looking like it said something - the worst of the three
// states, because an empty column at least looks empty.
//
// The test asks the font files themselves, not a screenshot and not a text
// layer: a missing glyph still leaves its character in the PDF's text, so
// `pdftotext` finds it and proves nothing. Coverage is read out of each face's
// cmap, which is the same table the writer consults when it picks a glyph.
//
// The second test is the tripwire for the first one's blind spot. The engine
// carries symbols no face draws - `✓`/`✗` in the wall fire row, `⚠` in a
// warning step, `●`/`◐`/`○`/`◇` in a source badge, `▣`/`▷`/`◆` in the
// reference badge - and they are harmless today only because the report prints
// `source.reference` and never a badge, a step, or a source's whole line. The
// day a page prints one, the symbols arrive with it, and this file says so.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/report_fonts.dart';

/// The code points a TrueType face can draw, read from its cmap.
///
/// Formats 4 and 12 are the two a text face uses: 4 for the basic plane, 12 for
/// everything above it. A code point maps to glyph 0 when the face has no
/// drawing for it, so a zero is not coverage.
Set<int> _drawnBy(String path) {
  final Uint8List bytes = File(path).readAsBytesSync();
  final ByteData d = ByteData.sublistView(bytes);
  final int tables = d.getUint16(4);
  int cmap = -1;
  for (int i = 0; i < tables; i++) {
    final int rec = 12 + i * 16;
    final String tag = String.fromCharCodes(bytes.sublist(rec, rec + 4));
    if (tag == 'cmap') {
      cmap = d.getUint32(rec + 8);
      break;
    }
  }
  if (cmap < 0) {
    throw StateError('$path has no cmap table, so it is not a face the writer '
        'can pick a glyph from');
  }
  final Set<int> out = <int>{};
  final int encodings = d.getUint16(cmap + 2);
  for (int i = 0; i < encodings; i++) {
    final int rec = cmap + 4 + i * 8;
    final int off = cmap + d.getUint32(rec + 4);
    final int format = d.getUint16(off);
    if (format == 4) {
      final int segX2 = d.getUint16(off + 6);
      final int seg = segX2 ~/ 2;
      final int endOff = off + 14;
      final int startOff = endOff + segX2 + 2;
      final int deltaOff = startOff + segX2;
      final int rangeOff = deltaOff + segX2;
      for (int s = 0; s < seg; s++) {
        final int end = d.getUint16(endOff + s * 2);
        final int start = d.getUint16(startOff + s * 2);
        if (start == 0xFFFF && end == 0xFFFF) continue;
        final int delta = d.getInt16(deltaOff + s * 2);
        final int ro = d.getUint16(rangeOff + s * 2);
        for (int c = start; c <= end; c++) {
          if (ro == 0) {
            if (((c + delta) & 0xFFFF) != 0) out.add(c);
          } else {
            final int gi = d.getUint16(rangeOff + s * 2 + ro + (c - start) * 2);
            if (gi != 0) out.add(c);
          }
        }
      }
    } else if (format == 12) {
      final int groups = d.getUint32(off + 12);
      for (int g = 0; g < groups; g++) {
        final int gr = off + 16 + g * 12;
        final int start = d.getUint32(gr);
        final int end = d.getUint32(gr + 4);
        if (d.getUint32(gr + 8) == 0) continue;
        for (int c = start; c <= end; c++) {
          out.add(c);
        }
      }
    }
  }
  return out;
}

/// The text a file writes, with its comments removed.
///
/// A symbol named in a comment is not printed, and failing on one would teach
/// whoever hits it to delete the explanation instead of the mark.
String _written(String path) {
  String s = File(path).readAsStringSync();
  s = s.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), ' ');
  return s.replaceAll(RegExp(r'//[^\n]*'), ' ');
}

void main() {
  test('every character the report writes has a glyph in a bundled face', () {
    final List<Set<int>> faces = <Set<int>>[
      _drawnBy(ReportFonts.latinAsset),
      _drawnBy(ReportFonts.boldAsset),
      _drawnBy(ReportFonts.arabicAsset),
    ];
    // A face that parsed to nothing would pass every assertion below by
    // accident, so the reader proves itself before it is trusted.
    for (final Set<int> f in faces) {
      expect(f.length, greaterThan(300),
          reason: 'a cmap that reads as empty or nearly empty is a broken '
              'reader, not a font with no glyphs');
    }
    final Map<String, List<String>> uncovered = <String, List<String>>{};
    for (final FileSystemEntity e in Directory('lib/report')
        .listSync(recursive: true)
        .where((FileSystemEntity e) => e.path.endsWith('.dart'))) {
      final String name = e.path.substring('lib/report/'.length);
      final List<String> lines = _written(e.path).split('\n');
      for (int i = 0; i < lines.length; i++) {
        for (final int rune in lines[i].runes) {
          if (rune < 0x80) continue;
          if (faces.any((Set<int> f) => f.contains(rune))) continue;
          uncovered
              .putIfAbsent(String.fromCharCode(rune), () => <String>[])
              .add('$name:${i + 1}');
        }
      }
    }
    expect(uncovered, isEmpty,
        reason: 'these characters are written to the page and no face the PDF '
            'loads has a drawing for them, so they print as nothing: '
            '${uncovered.entries.map((MapEntry<String, List<String>> e) => '${e.key} (U+${e.key.runes.first.toRadixString(16).toUpperCase()}) at ${e.value.take(3).join(", ")}').join("; ")}');
  });

  test('the report never prints a badge or a step, where the symbols live', () {
    // The engine's own strings carry glyphs no bundled face draws. They are
    // harmless while the report reads `source.reference` and nothing else, and
    // this is the test that notices when that stops being true.
    final List<String> reached = <String>[];
    for (final FileSystemEntity e in Directory('lib/report')
        .listSync(recursive: true)
        .where((FileSystemEntity e) => e.path.endsWith('.dart'))) {
      final String text = _written(e.path);
      for (final String token in <String>['badge', 'StepValue']) {
        if (text.contains(token)) {
          reached.add('${e.path.substring("lib/report/".length)} uses $token');
        }
      }
    }
    expect(reached, isEmpty,
        reason: 'a badge and a step both carry symbols (U+2713, U+2717, U+26A0, '
            'U+25CF, U+25D0, U+25CB, U+25C7, U+25A3, U+25B7, U+25C6) that no '
            'bundled face draws: $reached');
  });
}
