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
}
