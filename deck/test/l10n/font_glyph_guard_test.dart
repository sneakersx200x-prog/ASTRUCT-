// Every character the app prints, and whether the fonts can print it.
//
// A glyph the font does not hold comes out as an empty box: `⌀16` printed as a
// rectangle, and the bar call said nothing. It happened three times in three
// different screens, because nothing ever asked the font what it can draw. This
// test asks, once, for every character in the app's own words: the dictionary's
// Arabic, its English keys, and the units.
//
// The fonts are the two the app ships for text (Inter and IBM Plex Sans Arabic)
// and the icon font is not read here: an icon is addressed by its own codepoint
// and is drawn by the icon font, not by the text font.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart';

/// The codepoints a TrueType font can draw, read from its own `cmap` table.
///
/// Formats 4 and 12 are the two a text font ships: 4 for the basic multilingual
/// plane and 12 for everything above it. A font with neither is a font this test
/// cannot read, and it says so rather than passing silently.
Set<int> _codepoints(String path) {
  final Uint8List b = File(path).readAsBytesSync();
  final ByteData d = ByteData.sublistView(b);
  final int numTables = d.getUint16(4);
  int? cmapOffset;
  for (int i = 0; i < numTables; i++) {
    final int rec = 12 + i * 16;
    final String tag = String.fromCharCodes(b.sublist(rec, rec + 4));
    if (tag == 'cmap') {
      cmapOffset = d.getUint32(rec + 8);
      break;
    }
  }
  expect(cmapOffset, isNotNull, reason: '$path holds no cmap table');
  final int base = cmapOffset!;
  final int count = d.getUint16(base + 2);
  final Set<int> out = <int>{};
  for (int i = 0; i < count; i++) {
    final int rec = base + 4 + i * 8;
    final int sub = base + d.getUint32(rec + 4);
    final int format = d.getUint16(sub);
    if (format == 4) {
      final int segX2 = d.getUint16(sub + 6);
      final int segs = segX2 ~/ 2;
      final int ends = sub + 14;
      final int starts = ends + segX2 + 2;
      final int deltas = starts + segX2;
      final int ranges = deltas + segX2;
      for (int s = 0; s < segs; s++) {
        final int end = d.getUint16(ends + s * 2);
        final int start = d.getUint16(starts + s * 2);
        final int delta = d.getInt16(deltas + s * 2);
        final int rangeOffset = d.getUint16(ranges + s * 2);
        for (int c = start; c <= end && c != 0xFFFF; c++) {
          if (rangeOffset == 0) {
            out.add((c + delta) & 0xFFFF);
          } else {
            final int gi = d.getUint16(
              ranges + s * 2 + rangeOffset + (c - start) * 2,
            );
            if (gi != 0) out.add(c);
          }
        }
      }
    } else if (format == 12) {
      final int groups = d.getUint32(sub + 12);
      for (int g = 0; g < groups; g++) {
        final int rec2 = sub + 16 + g * 12;
        final int start = d.getUint32(rec2);
        final int end = d.getUint32(rec2 + 4);
        for (int c = start; c <= end; c++) {
          out.add(c);
        }
      }
    }
  }
  return out;
}

void main() {
  test('every character the app prints has a glyph in one of its fonts', () {
    final Set<int> glyphs = <int>{
      ..._codepoints('assets/fonts/Inter.ttf'),
      ..._codepoints('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
      ..._codepoints('assets/fonts/NotoSansArabic-Regular.ttf'),
    };
    expect(glyphs.length, greaterThan(500), reason: 'the fonts were read');

    // The words: what the dictionary prints, in both languages, plus the units
    // the app writes beside a number.
    final StringBuffer all = StringBuffer();
    for (final MapEntry<String, String> e in translations.entries) {
      all.write(e.key);
      all.write(e.value);
    }
    for (final String u in unitKeys()) {
      all.write(u);
      all.write(unitOf(u));
    }

    // The bidi controls and the invisible marks are not drawn: they order a run
    // and they are in the strings on purpose. A font holds no glyph for them and
    // needs none.
    bool invisible(int r) =>
        r == 0x0A ||
        r == 0x0D ||
        r == 0x09 ||
        r == 0xFEFF ||
        (r >= 0x200B && r <= 0x200F) ||
        (r >= 0x202A && r <= 0x202E) ||
        (r >= 0x2060 && r <= 0x2064) ||
        (r >= 0x2066 && r <= 0x2069);

    final Set<String> missing = <String>{};
    for (final int rune in all.toString().runes) {
      if (invisible(rune)) continue;
      if (!glyphs.contains(rune)) {
        missing.add('U+${rune.toRadixString(16).toUpperCase().padLeft(4, '0')} '
            '(${String.fromCharCode(rune)})');
      }
    }
    expect(
      missing,
      isEmpty,
      reason: 'these characters print as empty boxes:\n${missing.join('\n')}',
    );
  });

  test('the bar call is written in a diameter the fonts can draw', () {
    // The three screens that write a bar call, and the one character that broke
    // them: the diameter sign U+2300 is in neither text font.
    final Set<int> glyphs = <int>{
      ..._codepoints('assets/fonts/Inter.ttf'),
      ..._codepoints('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
    };
    for (final String bar in <String>['Ø', '×', '·']) {
      expect(
        glyphs.contains(bar.runes.first),
        isTrue,
        reason: '"$bar" is part of a bar call and the fonts do not draw it',
      );
    }
    expect(
      glyphs.contains(0x2300),
      isFalse,
      reason: 'the diameter sign U+2300 is what printed as a box; if a font '
          'ever ships it, this test can be relaxed on purpose',
    );
  });

  test('every character in a string the screens print has a glyph', () {
    // The dictionary is not the only place a screen's text comes from: a
    // sentence written straight into a painter is printed too, and it was a
    // symbol written straight into a painter - the diameter sign - that came
    // out as a box. This walks the app's own source and reads the literals.
    final Set<int> glyphs = <int>{
      ..._codepoints('assets/fonts/Inter.ttf'),
      ..._codepoints('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
      ..._codepoints('assets/fonts/NotoSansArabic-Regular.ttf'),
    };
    bool invisible(int r) =>
        r == 0x0A ||
        r == 0x0D ||
        r == 0x09 ||
        r == 0xFEFF ||
        (r >= 0x200B && r <= 0x200F) ||
        (r >= 0x202A && r <= 0x202E) ||
        (r >= 0x2060 && r <= 0x2064) ||
        (r >= 0x2066 && r <= 0x2069);
    final RegExp literal = RegExp(r"""'([^'\\\n]*)'""");
    final Map<String, String> missing = <String, String>{};
    for (final File f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final String line in f.readAsLinesSync()) {
        final String t = line.trimLeft();
        if (t.startsWith('//') || t.startsWith('///')) continue;
        for (final RegExpMatch m in literal.allMatches(line)) {
          final String text = m.group(1)!;
          if (text.contains(r'$') || text.contains(r'\\')) continue;
          for (final int r in text.runes) {
            if (invisible(r) || glyphs.contains(r)) continue;
            missing['U+${r.toRadixString(16).toUpperCase().padLeft(4, '0')} '
                '(${String.fromCharCode(r)})'] = '${f.path}: ${line.trim()}';
          }
        }
      }
    }
    expect(
      missing,
      isEmpty,
      reason: 'these characters print as empty boxes:\n'
          '${missing.entries.map((MapEntry<String, String> e) => '${e.key} at ${e.value}').join('\n')}',
    );
  });
}
