import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/bar_schedule_dxf.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/report/plate_page.dart';

import 'dxf_guard.dart';
import '../fixtures/cover_fixture.dart';

// The general bar schedule is the sheet the whole set is cut from: every mark on
// every plate is a row here, and every row is a bar somebody bends. A mark on a
// plate with no row is steel guessed at the site.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
    fcu: 30,
    fy: 400,
    nFloors: 5,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  );
  final m = BuildingModel.forTests(xSpans: const [5, 5, 5], ySpans: const [6, 6], floors: 5);
  final design = modelColumnDesign(m, const [], config);
  final schedules = [for (final g in design.groups) columnElementSchedule(g, fcu: 30, fy: 400)];

  test('every bar the engine designed is a row in the table', () {
    final doc = BarScheduleDxf(schedules: schedules).build();
    final read = readDxf(doc.toDxf());
    final texts = read.texts.map((t) => t.text.trim()).toSet();
    var rows = 0;
    for (final s in schedules) {
      for (final r in s.rows) {
        rows++;
        expect(texts.contains(r.mark), isTrue,
            reason: '${r.mark} is designed and the schedule has no row for it');
      }
    }
    expect(rows, schedules.fold<int>(0, (a, s) => a + s.rows.length));
  });

  test('a row says its diameter, its cut and its count', () {
    final doc = BarScheduleDxf(schedules: schedules).build();
    final read = readDxf(doc.toDxf());
    final texts = read.texts.map((t) => t.text.trim()).toSet();
    for (final s in schedules.take(3)) {
      for (final r in s.rows) {
        expect(texts.contains(r.diameterMm.toStringAsFixed(0)), isTrue,
            reason: '${r.mark} has no diameter');
        expect(texts.contains(r.cutMm.toStringAsFixed(0)), isTrue,
            reason: '${r.mark} has no cut length');
        expect(texts.contains('${r.count}'), isTrue,
            reason: '${r.mark} has no count');
      }
    }
  });

  test('the schedule prints its own page', () async {
    final view = BarScheduleDxf(schedules: schedules, language: SheetLanguage.arabic).build();
    const title = 'GENERAL BAR SCHEDULE';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    const notes = [
      'كل الأطوال بالمليمترات. الأقطار بالمليمتر.',
      'صفوف الكمرات لسه مش متولدة: نتايج تصميم الكمرات مش في الحساب.',
    ];
    // The sheet is the register's, not the one this test would pick: the
    // register is the one place a plate's paper and scale are decided.
    final entry = PlateRegister.byNumber('S-12')!;
    // Not to scale is the register's word, and the plate prints it. A bar
    // schedule is a table of bars, not a drawing: a ratio on it is a claim
    // that somebody can measure off it, and the sheet says nothing of the kind.
    expect(entry.measuredScale, 'NTS');
    final paper = _paperOf(entry.measuredPaper);
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: 'S-12',
          scale: scale,
          project: 'Building A',
          date: DateTime.now(),
          level: 'GROUND',
          language: SheetLanguage.arabic,
          scheduleColumnMm: 0,
          notes: notes,
        );
    // The fit scale is what the view is laid out at; the plate states none, so
    // the frame is handed the words and never the number.
    final fit = SheetComposer(frame: frameFor(SheetFrame.noScale)).scaleFor(view);
    expect(fit, isNotNull);
    final composer = SheetComposer(frame: frameFor(SheetFrame.noScale))
      ..place(view, label: arTitle, scale: fit);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));

    // And the words are printed, with no ratio anywhere on the sheet.
    final printed = readDxf(doc.toDxf()).texts.map((t) => t.text.trim()).toList();
    expect(printed, contains('بدون مقياس'));
    for (final t in printed) {
      expect(t, isNot(contains('1:')), reason: 'a not-to-scale plate printed a '
          'ratio: "$t"');
      expect(t, isNot(contains(fit!.label)),
          reason: 'the fit scale leaked onto the sheet: "$t"');
    }
    final bytes = await PlatePage.pdf(doc);
    expect(String.fromCharCodes(bytes).startsWith('%PDF'), isTrue);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-12.pdf').writeAsBytesSync(bytes);
  });
}

/// The register's paper as the DXF frame wants it. The register holds the
/// paper as the words printed on the sheet - A1, A2, A3 - and this is the one
/// place the drawing stack turns them into its own enum.
SheetPaper _paperOf(String code) => switch (code.trim().toUpperCase()) {
      'A1' => SheetPaper.a1,
      'A2' => SheetPaper.a2,
      'A3' => SheetPaper.a3,
      'A4' => SheetPaper.a4,
      _ => throw StateError('the register names a paper this stack cannot plot: '
          '$code'),
    };
