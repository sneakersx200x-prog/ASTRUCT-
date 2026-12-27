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
        fitScale: true,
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
      // The scale is the finest on the ladder that fits this paper, and it is
      // printed: no view is printed coarser than the paper allows.
      expect(kPaperScaleLadder.contains(c.scale), isTrue, reason: v.title);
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

  test('the scale is fitted to the paper, not taken from a table', () {
    // The point of the ladder: the same view gets the finest scale its own
    // paper allows. A wide view on a narrow A4 prints coarser than on a shared
    // A3 - and a compact one prints finer. Both are the paper's answer.
    final StairSheets sheets = _sheets();
    StairSheetPainter sheetFor(StairView v) => StairSheetPainter(
      sheets: sheets,
      t: AppTokens.dark,
      rows: <List<String>>[<String>[v.title]],
      paperWidthMm: _a4w,
      paperHeightMm: _a4h,
      fitScale: true,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 5,
        date: '2026-12-27',
        scales: 'fitted',
      ),
    );

    final PaperScale side = sheetFor(sheets.side).layout(_a4w).single.scale;
    final PaperScale plan = sheetFor(sheets.plan).layout(_a4w).single.scale;
    final PaperScale section =
        sheetFor(sheets.section).layout(_a4w).single.scale;
    // The side view is 5 m long: on 190 mm of A4 it cannot be finer than the
    // shared sheet's 1:40, and it says so rather than pretending.
    expect(side.paperPerModel, lessThanOrEqualTo(1 / 40 + 1e-9));
    // The section and the plan are compact, and get finer paper than the shared
    // sheet gave them.
    expect(section.paperPerModel, greaterThan(kStairSheetScales['SECTION']!.paperPerModel));
    expect(plan.paperPerModel, greaterThanOrEqualTo(kStairSheetScales['PLAN']!.paperPerModel));
  });

  test('no two texts on a sheet sit on each other', () {
    // The rule that was missing, and the cheapest one there is: every text box
    // the sheet drew, against every other. A box that overlaps another is a
    // sentence a reader cannot read, whatever the reason for it.
    for (final StairView v in _sheets().all) {
      final StairSheetPainter sheet = StairSheetPainter(
        sheets: _sheets(),
        t: AppTokens.dark,
        rows: <List<String>>[<String>[v.title]],
        paperWidthMm: _a4w,
        paperHeightMm: _a4h,
        fitScale: true,
        title: SheetTitle(
          project: 'ASTRUCT - sample',
          sheetNumber: 1,
          sheetCount: 5,
          date: '2026-12-27',
          scales: 'fitted',
        ),
        labelStyle: const TextStyle(fontFamily: 'Roboto'),
      );
      final double px = DrawingScale.pxForMm(_a4w);
      final double py = DrawingScale.pxForMm(_a4h);
      sheet.paint(Canvas(ui.PictureRecorder()), Size(px, py));
      final List<Rect> rects = sheet.paintedTextRects;
      expect(rects, isNotEmpty, reason: v.title);
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          final Rect a = rects[i], b = rects[j];
          final Rect hit = a.intersect(b);
          if (hit.width > 0.5 && hit.height > 0.5) {
            fail('${v.title}: two texts overlap by '
                '${hit.width.toStringAsFixed(1)} x '
                '${hit.height.toStringAsFixed(1)} px');
          }
        }
        expect(rects[i].left, greaterThanOrEqualTo(0), reason: v.title);
        expect(rects[i].right, lessThanOrEqualTo(px), reason: v.title);
        expect(rects[i].top, greaterThanOrEqualTo(0), reason: v.title);
        expect(rects[i].bottom, lessThanOrEqualTo(py), reason: v.title);
      }
    }
  });
}
