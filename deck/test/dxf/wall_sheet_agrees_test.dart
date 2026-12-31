import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/wall_dxf.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';

import 'dxf_guard.dart';

// Main read S-12 and found the table listing W1-H at Ø8@200 while the words
// beside the drawing said phi 10 @ 200. Whichever of the two numbers was right,
// the plate stated one bar twice and differently, and a man counts his steel off
// the drawing and orders it off the table.
//
// The guard reads the written plate, not the functions: the call printed on the
// sheet and the call listed in the schedule, both from the same WallDesign. It
// also holds the sheet to one statement per direction, because two statements
// of the same bar are two chances to disagree.
void main() {
  const wallInput = WallInput(
    id: 'W1',
    t: 200,
    length: 5000,
    height: 3200,
    qU: 40,
    rhoPct: 0.5,
    puKn: 500,
    k: 1.0,
    m1Knm: 10,
    m2Knm: 30,
    lf: 1.0,
  );
  const wallConfig = WallConfig(
    fcu: 30,
    fy: 400,
    fcd: 20,
    dc: 16,
    dcs: 8,
    ka: 1,
    cbd: 1,
    cover: 25,
  );
  final wall = designWall(wallInput, wallConfig);
  final schedule = wallElementSchedule(wall, fcu: 30, fy: 400);

  /// The plate as it is written, composed here so the guard reads the file the
  /// site gets and not the pieces it was built from.
  String writtenPlate({required SheetLanguage language}) {
    final view = WallDxf(
      wall: wall,
      coverMm: wallConfig.cover,
      fcu: 30,
      fy: 400,
      projectName: 'Building A',
      date: DateTime(2026, 12, 27),
    ).build(sheet: false, numbers: false);
    final notes = const [
      'All dimensions in millimetres unless stated otherwise.',
      'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
      'Bar marks refer to the schedule on the right of this sheet.',
    ];
    final paper = SheetComposer.paperFor(view, notes: notes);
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'WALL DETAILS',
        number: 'S-11',
        scale: 'as noted',
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: 'TYPICAL FLOOR',
        notes: notes,
      ),
    );
    final scale = probe.scaleFor(view)!;
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'WALL DETAILS',
        number: 'S-11',
        scale: scale.label,
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: 'TYPICAL FLOOR',
        notes: language == SheetLanguage.arabic
            ? [for (final n in notes) SheetFrame.arabicOf(n) ?? n]
            : notes,
        unitsPerMm: scale.denominator,
        language: language,
      ),
    )..place(view, label: 'WALL W1', scale: scale);
    composer.schedule(schedule);
    composer.panel(
      WallDxf(
        wall: wall,
        coverMm: wallConfig.cover,
        fcu: 30,
        fy: 400,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).numbersBlock(),
    );
    expect(composer.problems, isEmpty,
        reason: 'S-11: ${composer.problems.join('; ')}');
    return composer.build().toDxf();
  }

  /// `VERTICAL: phi 10 @ 150 c/c, both faces` read back as its two numbers.
  ({double dia, double sp, String line}) sheetCall(
    List<DxfText> texts,
    String direction,
  ) {
    final hits = [
      for (final t in texts)
        if (t.text.trimLeft().startsWith('$direction:')) t.text,
    ];
    expect(hits, hasLength(1),
        reason: 'the sheet must state $direction once, and it states it '
            '${hits.length} times: $hits');
    final m = RegExp(r'([0-9.]+)\s*@\s*([0-9.]+)').firstMatch(hits.single);
    expect(m, isNotNull, reason: 'no diameter and spacing in "${hits.single}"');
    return (
      dia: double.parse(m!.group(1)!),
      sp: double.parse(m.group(2)!),
      line: hits.single,
    );
  }

  BarScheduleRow rowFor(String mark) =>
      schedule.rows.firstWhere((r) => r.mark == mark);

  test('the wall sheet prints the bar the schedule lists, in both languages',
      () {
    for (final language in SheetLanguage.values) {
      final texts = readDxf(writtenPlate(language: language)).texts;
      final pairs = [
        ('VERTICAL', 'W1-V', wall.barDiaMm, wall.barSpacingMm),
        ('HORIZONTAL', 'W1-H', wall.horizontalBarDiaMm, wall.horizontalBarSpacingMm),
      ];
      for (final (direction, mark, designDia, designSp) in pairs) {
        final sheet = sheetCall(texts, direction);
        final row = rowFor(mark);
        expect(
          [sheet.dia, sheet.sp],
          [row.diameterMm, row.spacingMm],
          reason: '$direction on the sheet: "${sheet.line}" - the schedule '
              'lists $mark as Ø${row.diameterMm}@${row.spacingMm}. One design, '
              'one call, two numbers.',
        );
        expect(
          [sheet.dia, sheet.sp],
          [designDia, designSp],
          reason: '$direction on the sheet: "${sheet.line}" - the design chose '
              'Ø$designDia@$designSp.',
        );
      }
    }
  });
}
