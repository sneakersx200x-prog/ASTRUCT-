// One view, one A4 sheet.
//
// Five views on a shared A3 do not fit at 2.5 mm text - the scales had to come
// down to 1:40 and 1:50 and the labels still crowded. A shop drawing is one
// view on one sheet at a scale it can be read at, with its own notes block and
// its own title block. The rule when a view does not fit is not "a smaller
// scale": it is "its own sheet".
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/painters/drawing_scale.dart';
import 'package:astruct/painters/stair_view_painter.dart';
import 'package:astruct/theme/tokens.dart';

const double _a4w = 210, _a4h = 297;

StairSheets _sheets() {
  const StairSpaceInput space = StairSpaceInput();
  final StairDetail d = StairDetailer.detail(
    spaceInput: space,
    base: const StairInput(fy: 400, fcu: 25, coverMm: 20),
    space: StairSpaceSolver.solve(space),
  );
  return StairDrawing.sheets(d);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every view has an A4 sheet it fits on at a printed scale', () {
    for (final StairView v in _sheets().all) {
      final StairSheetPainter sheet = StairSheetPainter(
        sheets: _sheets(),
        t: AppTokens.dark,
        rows: <List<String>>[<String>[v.title]],
        paperWidthMm: _a4w,
        paperHeightMm: _a4h,
        sheetScales: kStairViewSheetScales,
        title: SheetTitle(
          project: 'ASTRUCT - sample',
          sheetNumber: 1,
          sheetCount: 5,
          date: '2026-12-27',
          scales: (kStairViewSheetScales[v.title] ?? const PaperScale(1 / 30))
              .label,
        ),
        labelStyle: const TextStyle(fontFamily: 'Roboto'),
      );
      final List<StairSheetCell> cells = sheet.layout(_a4w);
      expect(cells.length, 1, reason: v.title);
      final StairSheetCell c = cells.single;
      expect(c.scale, kStairViewSheetScales[v.title], reason: v.title);
      expect(c.leftMm, greaterThanOrEqualTo(10 - 1e-9), reason: v.title);
      expect(c.rightMm, lessThanOrEqualTo(_a4w - 10 + 1e-9), reason: v.title);
      expect(c.bottomMm, lessThanOrEqualTo(_a4h - 10 - sheet.titleBlockMm + 1e-9),
          reason: v.title);

      // And it draws: the sheet is a drawing, not a layout.
      final double px = DrawingScale.pxForMm(_a4w);
      final double py = DrawingScale.pxForMm(_a4h);
      sheet.paint(Canvas(ui.PictureRecorder()), Size(px, py));
      expect(sheet.lostDims, isNotNull, reason: v.title);
    }
  });

  test('a sheet of one view prints its scale finer than the shared sheet', () {
    // The point of the move: the same view, more paper, a bigger scale.
    final StairSheets sheets = _sheets();
    final StairView side = sheets.side;
    final StairSheetPainter alone = StairSheetPainter(
      sheets: sheets,
      t: AppTokens.dark,
      rows: <List<String>>[<String>[side.title]],
      paperWidthMm: _a4w,
      paperHeightMm: _a4h,
      sheetScales: kStairViewSheetScales,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 5,
        date: '2026-12-27',
        scales: '1:40',
      ),
    );
    expect(alone.layout(_a4w).single.scale, kStairViewSheetScales['SIDE VIEW']);
    expect(kStairViewSheetScales['PLAN']!.paperPerModel,
        greaterThan(kStairSheetScales['PLAN']!.paperPerModel),
        reason: 'the plan is finer on its own A4 than on the shared A3');
  });
}
