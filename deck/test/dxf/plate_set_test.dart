import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/combined_footing_dxf.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/dxf/wall_dxf.dart';
import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/report/plate_page.dart';
import 'package:astruct/report/report_fonts.dart';

// The plates that were drawings and are sheets now.
//
// A writer that lays out its own page prints its own paper and its own scale, and
// the register cannot hold it to anything: S-03b stood at A1/1:20 in the register
// and printed A3/1:50, and nothing on the sheet said so. Each of these is a view
// composed on the sheet the register names, at the scale the register states, and
// the test fails when the composer cannot draw it there.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The fonts first: a plate composed before the measure is installed is laid
  // out on an estimate, and the same plate composed after it is laid out on the
  // font - S-10 printed 1:20 for the first tests in this file and 1:25 for the
  // ones that ran after PlatePage.pdf had loaded the faces.
  setUpAll(() async {
    await ReportFonts.load();
  });

  Future<({String number, double fillLong, double fillShort, String scale})>
      compose(String number, String title, dxfView) async {
    final entry = SheetRegister.byNumber(number)!;
    final paper = SheetRegister.sheetPaperOf(number)!;
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: number,
          scale: scale,
          project: 'Building A',
          date: DateTime.now(),
          level: 'GROUND',
          language: SheetLanguage.arabic,
          scheduleColumnMm: 0,
          notes: const ['كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.'],
        );
    final view = dxfView as dynamic;
    // ignore: avoid_print
    print('$number: the fill rule would take '
        '${SheetComposer.paperFor(view, notes: const ['كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.'])}');
    final chosen = SheetComposer(frame: frameFor('as noted')).scaleFor(view);
    expect(chosen, isNotNull, reason: '$number does not fit its sheet at all');
    expect(chosen!.label, entry.scale,
        reason: '$number prints at ${chosen.label} and the register says '
            '${entry.scale}');
    final composer = SheetComposer(frame: frameFor(chosen.label))
      ..place(view, label: arTitle, scale: chosen);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/$number.pdf').writeAsBytesSync(bytes);
    return (
      number: number,
      fillLong: composer.fillLong,
      fillShort: composer.fillShort,
      scale: chosen.label,
    );
  }

  test('S-03a prints on the register\'s sheet', () async {
    final design = CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(qAllKnm2: 200, fcu: 30, fy: 400),
    )!;
    final view = CombinedFootingDxf(
      design: design,
      projectName: 'Building A',
      date: DateTime.now(),
    ).build(sheet: false);
    final r = await compose('S-03a', 'COMBINED FOOTING DETAILS', view);
    // ignore: avoid_print
    print('S-03a plate: ${r.scale}, fill ${(r.fillLong * 100).toStringAsFixed(0)}% '
        'x ${(r.fillShort * 100).toStringAsFixed(0)}%');
  });

  test('S-10 prints on the register\'s sheet', () async {
    const input = StairInput(fy: 400, fcu: 25, coverMm: 20);
    final view = StairDxf(
      input: input,
      design: StairEngine.run(input),
      projectName: 'Building A',
      date: DateTime.now(),
    ).build(sheet: false);
    final r = await compose('S-10', 'STAIR PLAN AND SECTION', view);
    // ignore: avoid_print
    print('S-10 plate: ${r.scale}, fill ${(r.fillLong * 100).toStringAsFixed(0)}% '
        'x ${(r.fillShort * 100).toStringAsFixed(0)}%');
  });

  test('S-11 prints on the register\'s sheet', () async {
    const input = WallInput(
      id: 'W1',
      t: 200,
      length: 4000,
      height: 3000,
      qU: 40,
      puKn: 500,
      k: 1.0,
      m2Knm: 30,
      m1Knm: 10,
      lf: 1.0,
    );
    const config = WallConfig(
      fcu: 30,
      fy: 400,
      fcd: 20,
      dc: 16,
      dcs: 8,
      ka: 1,
      cbd: 1,
      cover: 25,
    );
    final view = WallDxf(
      wall: designWall(input, config),
      coverMm: config.cover,
      projectName: 'Building A',
      date: DateTime.now(),
    ).build(sheet: false);
    final r = await compose('S-11', 'WALL DETAILS', view);
    // ignore: avoid_print
    print('S-11 plate: ${r.scale}, fill ${(r.fillLong * 100).toStringAsFixed(0)}% '
        'x ${(r.fillShort * 100).toStringAsFixed(0)}%');
  });
}
