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

// The general bar schedule is the sheet the whole set is cut from: every mark on
// every plate is a row here, and every row is a bar somebody bends. A mark on a
// plate with no row is steel guessed at the site.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const config = ColumnsConfig(
    fcu: 30,
    fy: 400,
    nFloors: 5,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  );
  final m = BuildingModel(xSpans: const [5, 5, 5], ySpans: const [6, 6], floors: 5);
  final design = modelColumnDesign(m, const [], config);
  final schedules = [for (final g in design.groups) columnElementSchedule(g)];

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
      'صفوف الكمرات لسه مش متولّدة: نتايج تصميم الكمرات مش في الحساب.',
    ];
    // The sheet is the register's, not the one this test would pick: the
    // register is the one place a plate's paper and scale are decided.
    final entry = PlateRegister.byNumber('S-12')!;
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
    final chosen = SheetComposer(frame: frameFor('as noted')).scaleFor(view);
    expect(chosen, isNotNull);
    expect(chosen!.label, entry.measuredScale,
        reason: 'the plate prints at ${chosen.label} and the register says '
            '${entry.measuredScale}');
    final composer = SheetComposer(frame: frameFor(chosen!.label))
      ..place(view, label: arTitle, scale: chosen);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    // ignore: avoid_print
    print('S-12 plate: ${paper.widthMm}x${paper.heightMm} at ${chosen.label}, '
        'fill ${(composer.fillLong * 100).toStringAsFixed(0)}% x '
        '${(composer.fillShort * 100).toStringAsFixed(0)}%');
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
