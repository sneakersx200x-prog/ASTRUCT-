import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/column_details_dxf.dart';
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/report/plate_page.dart';

import 'dxf_guard.dart' hide DxfText;
import '../fixtures/cover_fixture.dart';

// The column details are where the schedule is used from: every section on the
// plate carries a code, and every code is a row. A section with no row is a
// column poured from memory; a row with no section is steel for a shape nobody
// can set out.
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

  test('one section per shape, and every group is named on the section it uses',
      () {
    final plan = ColumnDetailsDxf(groups: design.groups, coverMm: config.coverMm);
    final drawn = plan.sections;
    // The engine designs twenty-four groups; most of them are the same section.
    expect(design.groups.length, greaterThan(drawn.length),
        reason: 'the fixture is meant to have repeats, or this proves nothing');
    // Every group is named exactly once, on the section it is poured at.
    final named = [for (final d in drawn) ...d.codes];
    expect(named.length, design.groups.length);
    expect(named.toSet().length, design.groups.length,
        reason: 'a group is named on two sections, or on none');

    final doc = plan.build();
    final read = readDxf(doc.toDxf());
    final allText = read.texts.map((t) => t.text).join(' | ');
    for (final g in design.groups) {
      expect(allText.contains(g.code), isTrue,
          reason: '${g.code} is designed and no section names it');
    }
    // And each drawn section is at its own designed size and bars.
    for (final d in drawn) {
      expect(
          read.texts.any((t) =>
              t.text.contains('${d.section.bMm.toStringAsFixed(0)} × ${d.section.hMm.toStringAsFixed(0)}')),
          isTrue,
          reason: 'a section is not drawn at its designed size');
      expect(
          read.texts.any((t) =>
              t.text.contains('${d.section.barCount} φ${d.section.barDiaMm.toStringAsFixed(0)}')),
          isTrue,
          reason: 'a section does not carry its designed bars');
    }
  });

  test('the bars drawn are the bars the engine counts', () {
    final plan = ColumnDetailsDxf(groups: design.groups, coverMm: config.coverMm);
    for (final g in design.groups) {
      expect(plan.arrangedCount(g), g.barCount,
          reason: '${g.code} is drawn with ${plan.arrangedCount(g)} bars and the '
              'schedule counts ${g.barCount}: the two faces the engine sizes are '
              '2*barsPerFaceB + 2*barsPerFaceH - 4');
    }
    final doc = plan.build();
    final circles = doc.entities.whereType<DxfCircle>().length;
    final expected =
        plan.sections.fold<int>(0, (a, d) => a + d.section.barCount);
    expect(circles, expected,
        reason: 'the plate draws $circles bars and the engine designed $expected');
  });

  test('the steel is never drawn heavier than the concrete', () {
    final doc = ColumnDetailsDxf(groups: design.groups, coverMm: config.coverMm)
        .build();
    final steel = doc.layers.firstWhere((l) => l.name == 'steel');
    final concrete = doc.layers.firstWhere((l) => l.name == 'outline');
    expect(steel.lineWeightMm, lessThan(concrete.lineWeightMm!),
        reason: 'a bar drawn at the member\'s weight reads as an edge of the '
            'member');
  });

  test('the details print their own page', () async {
    final view = ColumnDetailsDxf(
            groups: design.groups, coverMm: config.coverMm, perRow: 4)
        .build();
    // The sheet is the one the fill rule takes, not a size picked by hand: four
    // sections at 1:5 on an A1 filled 57% x 76% - under the rule's floor on the
    // long side - and a plate two thirds white is a plate a man reads as
    // unfinished whatever is drawn on it.
    // Four across, not two: the plate is read at 1:10 either way - the scale
    // the register states - and two across left the sheet 22% long by 89% short
    // with the sections in a strip. Four across is 49% x 58% on the same paper
    // at the same scale, so the register is untouched and only the division of
    // the sheet moved.
    //
    // The sheet is the register's, not the one this test would pick.
    final entry = PlateRegister.byNumber('S-06')!;
    final paper = _paperOf(entry.measuredPaper);
    const title = 'COLUMN DETAILS';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: 'S-06',
          scale: scale,
          project: 'Building A',
          date: DateTime.now(),
          level: 'GROUND',
          language: SheetLanguage.arabic,
          // No bar schedule on this plate, so no column for one: an empty
          // column headed BAR SCHEDULE reads as a schedule that never arrived.
          scheduleColumnMm: 0,
          notes: const [
            'كل الأبعاد بالمليمترات إلا إذا ذكر غير ذلك.',
            'حديد الأعمدة في جدول S-12، والجدول لسه مش متولد.',
          ],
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
    print('S-06 plate: ${paper.widthMm}x${paper.heightMm} at ${chosen.label}, '
        'fill ${(composer.fillLong * 100).toStringAsFixed(0)}% x '
        '${(composer.fillShort * 100).toStringAsFixed(0)}%, '
        'paper the fill rule would take: ${SheetComposer.paperFor(view, notes: const ['كل الأبعاد بالمليمترات إلا إذا ذكر غير ذلك.'])}');
    final bytes = await PlatePage.pdf(doc);
    expect(String.fromCharCodes(bytes).startsWith('%PDF'), isTrue);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-06.pdf').writeAsBytesSync(bytes);
  });

  // Three numbers per section, and they have to agree: the bars drawn, the bars
  // the engine designed, and the number written under the section. Counted from
  // the drawing the writer produced - the circles inside the section's own
  // rectangle - not from the function that placed them.
  test('the bars drawn, the bars designed and the bars written agree', () {
    final plan = ColumnDetailsDxf(groups: design.groups, coverMm: config.coverMm);
    final doc = plan.build();
    final circles = doc.entities.whereType<DxfCircle>().toList();
    final drawn = plan.sections;
    final report = <String>[];
    for (var i = 0; i < drawn.length; i++) {
      final d = drawn[i];
      final g = d.section;
      // The section's own rectangle in the grid the writer lays out.
      final col = i % plan.perRow;
      final row = i ~/ plan.perRow;
      final x0 = col * plan.cellW;
      final y0 = -row * plan.cellH;
      final inside = circles
          .where((c) =>
              c.centre.x >= x0 - 0.01 &&
              c.centre.x <= x0 + g.bMm + 0.01 &&
              c.centre.y >= y0 - 0.01 &&
              c.centre.y <= y0 + g.hMm + 0.01)
          .length;
      final written = '${g.barCount} φ${g.barDiaMm.toStringAsFixed(0)}';
      report.add('${g.bMm.toStringAsFixed(0)}x${g.hMm.toStringAsFixed(0)}: '
          'drawn $inside, designed ${g.barCount}, written "$written"');
      expect(inside, g.barCount,
          reason: '${g.bMm}x${g.hMm}: $inside bars drawn, ${g.barCount} designed');
      // The number written under this section, read at this section's own x.
      final under = doc.entities
          .whereType<DxfText>()
          .where((t) =>
              (t.at.x - x0).abs() < 1 &&
              t.at.y < y0 &&
              t.at.y > y0 - plan.textHeightMm * 3.4)
          .map((t) => t.text.trim())
          .toList();
      expect(under, contains(written),
          reason: '${g.bMm}x${g.hMm}: the number under the section is '
              '${under.join(', ')} and not $written');
    }
    // ignore: avoid_print
    print('S-06 bars: ${report.join(' | ')}');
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
