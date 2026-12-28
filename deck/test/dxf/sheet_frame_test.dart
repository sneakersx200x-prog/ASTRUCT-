import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/sheet_frame.dart';

import 'dxf_guard.dart';

// The sheet around a drawing: the paper, the frame, the title block, the notes
// and the scale cell. It is held to the same rules as a writer: one language per
// line, a field with no value named rather than left blank, and every line
// inside the paper it is drawn on.
void main() {
  DxfDocument sheet({
    SheetPaper paper = SheetPaper.a3,
    String? project = 'Test project',
    String? level = '-1.500 m',
    List<String> notes = const [
      'Concrete 30 MPa, steel 400 MPa, cover as the member states.',
      'All dimensions in millimetres unless the sheet states otherwise.',
    ],
  }) {
    final doc = DxfDocument(title: 'Sheet');
    SheetFrame(
      paper: paper,
      title: 'FOUNDATION PLAN',
      number: 'S-02',
      scale: '1:100',
      project: project,
      level: level,
      notes: notes,
      date: DateTime(2026, 12, 27),
    ).draw(doc);
    return doc;
  }

  test('the paper is the paper it says it is', () {
    final a3 = SheetFrame(
      paper: SheetPaper.a3,
      title: 'X',
      number: 'S-00',
      scale: '1:100',
    );
    expect(a3.widthMm, 420);
    expect(a3.heightMm, 297);
    expect(SheetPaper.a2.widthMm, 594);
    expect(SheetPaper.a2.heightMm, 420);
  });

  test('A0 is a sheet the set can print on', () {
    // The set's papers run A4 to A0: the drawing that no smaller sheet carries
    // is plotted at A0 rather than squeezed onto the sheet below it, and the
    // frame on it is the same frame with the same margin.
    final a0 = SheetFrame(
      paper: SheetPaper.a0,
      title: 'X',
      number: 'S-00',
      scale: '1:100',
    );
    expect(SheetPaper.a0.widthMm, 841);
    expect(SheetPaper.a0.heightMm, 1189);
    expect(a0.widthMm, 841);
    expect(a0.heightMm, 1189);
    final a = a0.drawingArea;
    expect(a.right, greaterThan(a.left));
    expect(a.top, greaterThan(a.bottom));
  });

  test('the drawing area and the schedule column are inside the frame', () {
    final f = SheetFrame(
      paper: SheetPaper.a3,
      title: 'X',
      number: 'S-00',
      scale: '1:100',
    );
    const m = SheetPaper.marginMm;
    final a = f.drawingArea;
    final s = f.scheduleArea;
    expect(a.left, greaterThanOrEqualTo(m));
    expect(a.bottom, greaterThanOrEqualTo(m));
    expect(a.top, lessThanOrEqualTo(297 - m));
    expect(a.right, lessThanOrEqualTo(420 - m));
    expect(s.right, lessThanOrEqualTo(420 - m));
    expect(s.left, a.right, reason: 'the column starts where the drawing stops');
    expect(a.right, greaterThan(a.left));
    expect(a.top, greaterThan(a.bottom));
  });

  test('the title block carries the fields a set is filed by', () {
    final text = sheet().toDxf();
    expect(text, contains('FOUNDATION PLAN'));
    expect(text, contains('Sheet S-02'));
    expect(text, contains('Scale 1:100'));
    expect(text, contains('Rev A'));
    expect(text, contains('Date 2026-12-27'));
    expect(text, contains('Project: Test project'));
    expect(text, contains('Level: -1.500 m'));
    expect(text, contains('ASTRUCT'));
  });

  test('a value the caller does not hold is named, not left blank', () {
    final text = sheet(project: null, level: null).toDxf();
    expect(text, contains('Project: not stated'));
    expect(text, contains('Level: not stated'));
  });

  test('the notes are numbered and wrapped inside the sheet', () {
    final text = sheet(
      notes: const [
        'The foundation is designed on an allowable bearing pressure of 250 kN/m2 '
            'from the soil report, and no other pressure applies to it.',
      ],
    ).toDxf();
    final labels = readDxf(text).texts.map((t) => t.text).toList();
    expect(labels.any((l) => l.startsWith('1. ')), isTrue);
    expect(labels.any((l) => l.contains('NOTES')), isTrue);
    final f = SheetFrame(
      paper: SheetPaper.a3,
      title: 'X',
      number: 'S-00',
      scale: '1:100',
    );
    for (final l in labels) {
      expect(l.length * 3.2 * 0.7, lessThan(f.drawingArea.right),
          reason: 'a note wider than the sheet: $l');
    }
  });

  test('the scale is a standard one, and the fit snaps down to it', () {
    // 15 m of building on 380 mm of paper needs 39.5, so the sheet is 1:50.
    expect(SheetScale.fit(15000, 380), SheetScale.s1to50);
    // 30 m on the same paper needs 79, so 1:100.
    expect(SheetScale.fit(30000, 380), SheetScale.s1to100);
    // Nothing standard holds 400 m on 380 mm: the sheet says it does not fit
    // rather than printing 1:1053.
    expect(SheetScale.fit(400000, 380), isNull);
  });

  test('every line is one language and sits inside the paper', () {
    final text = sheet().toDxf();
    final arabic = RegExp(r'[\u0600-\u06FF]');
    final pairs = dxfPairs(text);
    var l = double.infinity, b = double.infinity;
    var r = -double.infinity, t = -double.infinity;
    void add(double x, double y) {
      if (x < l) l = x;
      if (y < b) b = y;
      if (x > r) r = x;
      if (y > t) t = y;
    }

    var i = 0;
    while (i < pairs.length) {
      if (pairs[i].$1 != 0) {
        i++;
        continue;
      }
      final kind = pairs[i].$2.trim();
      var j = i + 1;
      final codes = <int, List<String>>{};
      while (j < pairs.length && pairs[j].$1 != 0) {
        codes.putIfAbsent(pairs[j].$1, () => []).add(pairs[j].$2.trim());
        j++;
      }
      if (kind == 'LINE') {
        add(double.parse(codes[10]![0]), double.parse(codes[20]![0]));
        add(double.parse(codes[11]![0]), double.parse(codes[21]![0]));
      }
      if (kind == 'LWPOLYLINE') {
        final xs = codes[10] ?? const <String>[];
        final ys = codes[20] ?? const <String>[];
        for (var k = 0; k < xs.length && k < ys.length; k++) {
          add(double.parse(xs[k]), double.parse(ys[k]));
        }
      }
      i = j;
    }

    expect(l, greaterThanOrEqualTo(-0.001));
    expect(b, greaterThanOrEqualTo(-0.001));
    expect(r, lessThanOrEqualTo(420.001));
    expect(t, lessThanOrEqualTo(297.001));

    for (final label in readDxf(text).texts) {
      expect(arabic.hasMatch(label.text), isFalse,
          reason: 'a line carries Arabic: ${label.text}');
      final box = label.box;
      expect(
        box.l >= 0 && box.r <= 420 && box.b >= 0 && box.t <= 297,
        isTrue,
        reason: 'text "${label.text}" measures (${box.l.round()}..'
            '${box.r.round()}, ${box.b.round()}..${box.t.round()})',
      );
    }

    final out = Directory('/tmp/astruct-dxf');
    if (!out.existsSync()) out.createSync(recursive: true);
    File('${out.path}/sheet-frame-a3.dxf').writeAsStringSync(text);
  });
  // The plate is drawn twice from one design: the paper the site reads and the
  // DXF AutoCAD opens. AutoCAD breaks the Arabic encoding, so the DXF is
  // English whatever the app is set to, and the language is a parameter on the
  // frame and never a test inside the drawing code.
  DxfDocument plateIn(SheetLanguage language) {
    final doc = DxfDocument(title: 'Sheet');
    SheetFrame(
      paper: SheetPaper.a3,
      title: 'WALL DETAILS',
      number: 'S-12',
      scale: '1:20',
      project: 'Building A',
      date: DateTime(2026, 12, 27),
      level: 'TYPICAL FLOOR',
      // The notes are handed in already in the plate's language: the frame
      // draws the words it is given, and the composer owns which language the
      // words are in.
      notes: language == SheetLanguage.arabic
          ? const [
              'كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.',
              'أرقام أسياخ الحديد تُقرأ من الجدول على يمين اللوحة.',
            ]
          : const [
              'All dimensions in millimetres unless stated otherwise.',
              'Bar marks refer to the schedule on the right of this sheet.',
            ],
      language: language,
    ).draw(doc);
    return doc;
  }

  test('the DXF carries no Arabic at all, whatever the app is set to', () {
    final texts = readDxf(plateIn(SheetLanguage.english).toDxf())
        .texts
        .map((t) => t.text)
        .toList();
    final arabic = texts.where((t) => RegExp(r'[\u0600-\u06FF]').hasMatch(t));
    expect(arabic, isEmpty,
        reason: 'the DXF is the file AutoCAD opens and Arabic breaks there: '
            '${arabic.join(' | ')}');
    expect(texts, contains('WALL DETAILS'));
    expect(texts, contains('NOTES'));
  });

  test('the paper carries both languages, the Arabic first and above', () {
    final doc = plateIn(SheetLanguage.arabic);
    final texts = readDxf(doc.toDxf()).texts;

    final titleAr = texts.firstWhere((t) => t.text == 'تفاصيل الحوائط');
    final titleEn = texts.firstWhere((t) => t.text == 'WALL DETAILS');
    expect(titleAr.y, greaterThan(titleEn.y),
        reason: 'the Arabic sits above its English twin: Arabic at '
            '${titleAr.y.round()}, English at ${titleEn.y.round()}');
    expect(titleAr.height, greaterThan(titleEn.height),
        reason: 'the Arabic is the larger line, the English is set under it');

    // The notes are the sheet's own words, in the language the site reads.
    expect(texts.any((t) => t.text.contains('كل الأبعاد بالمليمترات')), isTrue,
        reason: 'note 1 is Arabic on an Arabic plate');
    // The date keeps its own order: inside an Arabic line 2026-12-27 prints
    // 27-12-2026, so it is its own entity.
    expect(texts.any((t) => t.text == '2026-12-27'), isTrue,
        reason: 'the date is drawn as its own Latin run');
  });

  // Main's catch on the Arabic plate: the view label's Arabic line and its
  // English line took the same vertical space, and the Rev and Date cells did
  // too. The rule behind both is that two lines need the height of two lines,
  // so the guard is general: no two words on a plate may overlap.
  test('no two words on a plate overlap, in either language', () {
    for (final language in SheetLanguage.values) {
      final texts = readDxf(plateIn(language).toDxf()).texts;
      for (var i = 0; i < texts.length; i++) {
        final a = texts[i].box;
        for (var j = i + 1; j < texts.length; j++) {
          final b = texts[j].box;
          final overlapX = a.l < b.r - 0.05 && b.l < a.r - 0.05;
          final overlapY = a.b < b.t - 0.05 && b.b < a.t - 0.05;
          expect(overlapX && overlapY, isFalse,
              reason: '$language: "${texts[i].text}" at '
                  '(${a.l.round()}..${a.r.round()}, ${a.b.round()}..${a.t.round()}) '
                  'sits on "${texts[j].text}" at '
                  '(${b.l.round()}..${b.r.round()}, ${b.b.round()}..${b.t.round()})');
        }
      }
    }
  });

  // Main's catch on the view label: the same sentence was printed twice, once
  // in each language, with the name and the ratio on both lines. Two lines are
  // not two copies. A block that writes the same words twice is a block that
  // will do it again on the next field, so the guard counts them.
  test('no block writes the same words twice', () {
    for (final language in SheetLanguage.values) {
      final texts = readDxf(plateIn(language).toDxf())
          .texts
          .map((t) => t.text.trim())
          .where((t) => t.length > 4)
          .toList();
      final seen = <String, int>{};
      for (final t in texts) {
        seen[t] = (seen[t] ?? 0) + 1;
      }
      final twice = seen.entries.where((e) => e.value > 1).toList();
      expect(twice, isEmpty,
          reason: '$language: written twice on one plate: '
              '${twice.map((e) => '"${e.key}" x${e.value}').join(', ')}');
    }
  });

}
