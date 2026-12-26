// What an Arabic word does when it is written into a DXF.
//
// There were three ways to put it in and no decision: the plain word, the word
// pre-shaped into presentation forms, or the word escaped as \U+XXXX. This test
// is the decision, and it is here because the failure it prevents is a sheet
// that opens in AutoCAD with every Arabic word as a box.
//
// The decision: the plain word, in the file's own UTF-8, and a TrueType text
// style. AutoCAD 2007 and later read a DXF as Unicode; a TEXT entity in a
// TrueType face is shaped and set right to left by AutoCAD itself, so the file
// holds the word as it is typed. Pre-shaping it first would make AutoCAD shape
// it twice, and an escaped word is a string no reader can search or edit.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/shop_sheet.dart';

/// True for a string that carries an Arabic letter.
bool _hasArabic(String s) => s.runes.any((r) => r >= 0x0600 && r <= 0x06FF);

void main() {
  test('an Arabic word is written as itself, in UTF-8', () {
    const word = 'عمود C1';
    final doc = DxfDocument(title: 'Arabic test');
    doc.layer('TEXT', 7);
    doc.text(word, x: 100, y: 1000, heightMm: 180, layer: 'TEXT');

    final decoded = utf8.decode(dxfBytes(doc));
    expect(
      decoded.contains(word),
      isTrue,
      reason: 'the word is in the file as itself',
    );
    expect(
      decoded.contains('?'),
      isFalse,
      reason: 'a substituted question mark is the boxes failure',
    );
  });

  test('the text style is a TrueType face, because an SHX font has no Arabic', () {
    final doc = DxfDocument(title: 'Arabic test');
    doc.text('عمود', x: 0, y: 0, heightMm: 100, layer: '0');
    final dxf = doc.toDxf();

    // The STYLE table's font file: the record's group code 3. An SHX name here
    // is the boxes failure, so the test holds the name itself.
    final record = dxf.substring(dxf.indexOf('AcDbTextStyleTableRecord'));
    final font = RegExp(r'\n\s*3\n([^\n]+)').firstMatch(record);
    expect(font, isNotNull, reason: 'the style names a font file');
    final name = font!.group(1)!.trim();
    expect(
      name.toLowerCase(),
      endsWith('.ttf'),
      reason: 'an SHX font cannot draw an Arabic letter',
    );
    expect(name.toLowerCase(), isNot('txt'));
  });

  test('a sheet carries its Arabic', () {
    // The sheets are where this matters: a plate whose notes are Arabic and
    // whose DXF holds boxes is a plate that opens and says nothing. This builds
    // the sheet's own frame with an Arabic note in it - the path every plate's
    // notes take - rather than a bare document.
    final sheet = ShopSheet(
      projectName: 'مشروع تجريبي',
      number: 'S-01',
      title: 'GENERAL NOTES',
      scale: 100,
      date: DateTime(2026, 12, 25),
    );
    final dxf = sheet
        .build(
          notes: const ['كل سيخ بعلامته وقطره وعدده وطوله'],
          levelLine: 'منسوب -1.500 م',
          coverLine: '50 مم',
        )
        .toDxf();
    final arabic = dxf.split('\n').where(_hasArabic).length;
    expect(
      arabic,
      greaterThan(4),
      reason: 'the note, the level, the cover and the project name',
    );
    expect(
      dxf.contains('arial.ttf'),
      isTrue,
      reason: 'the sheet names a TrueType font, so the words are not boxes',
    );
    expect(
      dxf.contains('?'),
      isFalse,
      reason: 'a question mark is the boxes failure in a file',
    );
  });
}
