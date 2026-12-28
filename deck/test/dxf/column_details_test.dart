import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/column_details_dxf.dart';
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/report/plate_page.dart';

import 'dxf_guard.dart';

// The column details are where the schedule is used from: every section on the
// plate carries a code, and every code is a row. A section with no row is a
// column poured from memory; a row with no section is steel for a shape nobody
// can set out.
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
  final design = modelColumnDesign(m, config);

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
    final view = ColumnDetailsDxf(groups: design.groups, coverMm: config.coverMm)
        .build();
    const paper = SheetPaper.a1;
    const title = 'COLUMN DETAILS';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: 'S-06',
          scale: scale,
          project: 'Building A',
          date: DateTime(2026, 12, 27),
          level: 'GROUND',
          language: SheetLanguage.arabic,
          scheduleColumnMm: 110,
          notes: const [
            'كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.',
            'حديد الأعمدة في جدول S-12، والجدول لسه مش متولّد.',
          ],
        );
    final chosen = SheetComposer(frame: frameFor('as noted')).scaleFor(view);
    expect(chosen, isNotNull);
    final composer = SheetComposer(frame: frameFor(chosen!.label))
      ..place(view, label: arTitle, scale: chosen);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    expect(String.fromCharCodes(bytes).startsWith('%PDF'), isTrue);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-06.pdf').writeAsBytesSync(bytes);
  });
}
