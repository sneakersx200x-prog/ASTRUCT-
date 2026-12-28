// Every drawing is checked at the size it prints at, not on a thumbnail.
//
// The rule, in the user's words: a pale, unclear sheet is a rejected sheet. A
// line that shows at 100% disappears at 40%, so a thumbnail is not evidence of
// anything. These checks are taken at 300 dpi on A3 - the paper the shop
// drawing is plotted on - and they hold three things: the thinnest line, the
// smallest text, and whether the ink on the page is dark ink at all.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/drawing_scale.dart';
import 'package:astruct/painters/stair_view_painter.dart';
import 'package:astruct/theme/tokens.dart';

StairSheets _sheets() {
  const StairSpaceInput space = StairSpaceInput();
  final StairDetail d = StairDetailer.detail(
    spaceInput: space,
    base: const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20),
    space: StairSpaceSolver.solve(space, project: _project()),
  );
  return StairDrawing.sheets(d);
}

/// The project the stair is solved against: the storey height lives in the
/// project, not in the stair's own space input.
Project _project({double storeyM = 3.0}) => Project(
  name: 'sample',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{'storeyHeightM': storeyM},
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every view prints its thinnest line and smallest text at 300 dpi', () {
    // The floors are the ones the sheet is drawn to; this asks the painter what
    // it actually used, at the scale it prints at. A pen weight that is fine on
    // a screen and a hair on paper fails here, before anyone plots it.
    final StairSheetPainter painter = StairSheetPainter(
      sheets: _sheets(),
      t: AppTokens.dark,
      rows: <List<String>>[<String>['SIDE VIEW']],
      fitScale: true,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 1,
        date: '2026-12-27',
        scales: '1:30 / 1:10 / 1:5',
      ),
      labelStyle: const TextStyle(fontFamily: 'Roboto'),
    );
    final double pxPerMm = DrawingScale.printDpi / 25.4;
    for (final StairSheetCell c in painter.layout(DrawingScale.a3WidthMm)) {
      final double pw = c.widthMm * pxPerMm;
      final double ph = c.heightMm * pxPerMm;
      final DrawingScale paper = DrawingScale.onSheet(
        widthMm: c.widthMm,
        px: pw,
        scale: c.scale,
      );
      final StairViewPainter vp = StairViewPainter(
        view: c.view,
        t: AppTokens.dark,
        paper: paper,
        frameMarginMm: 0,
        labelStyle: const TextStyle(fontFamily: 'Roboto'),
      );
      vp.paint(Canvas(ui.PictureRecorder()), Size(pw, ph));

      final double thinnest = vp.paintedStrokePx.reduce((a, b) => a < b ? a : b);
      final double smallest = vp.paintedTextPx.reduce((a, b) => a < b ? a : b);
      // 1.5 px at 300 dpi is 0.127 mm: below that a plotted line breaks up.
      expect(thinnest, greaterThanOrEqualTo(1.5),
          reason: '${c.view.title}: the thinnest line is '
              '${(thinnest / pxPerMm).toStringAsFixed(3)} mm');
      expect(smallest, greaterThanOrEqualTo(paper.px(DrawingScale.minTextMm)),
          reason: '${c.view.title}: the smallest text is '
              '${(smallest / pxPerMm).toStringAsFixed(2)} mm');
    }
  });

  test('the plotted sheet is dark ink, not a pale ghost', () async {
    // The raster half of the same rule: what comes out of the printer has to be
    // ink. Measured on the pixels of the whole A3 at 300 dpi.
    final double pxPerMm = DrawingScale.printDpi / 25.4;
    final double w = DrawingScale.a3WidthMm * pxPerMm;
    final double h = DrawingScale.a3HeightMm * pxPerMm;
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas canvas = Canvas(rec);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
    StairSheetPainter(
      sheets: _sheets(),
      t: AppTokens.dark,
      rows: <List<String>>[<String>['SIDE VIEW']],
      fitScale: true,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 1,
        date: '2026-12-27',
        scales: '1:30 / 1:10 / 1:5',
      ),
      labelStyle: const TextStyle(fontFamily: 'Roboto'),
    ).paint(canvas, Size(w, h));
    final ui.Image img =
        await rec.endRecording().toImage(w.round(), h.round());
    final ByteData? data =
        await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final Uint8List px = data!.buffer.asUint8List();

    int darkest = 255, dark = 0, sampled = 0;
    for (int y = 0; y < img.height; y += 3) {
      for (int x = 0; x < img.width; x += 3) {
        final int i = (y * img.width + x) * 4;
        final int v = ((px[i] + px[i + 1] + px[i + 2]) / 3).round();
        if (v < darkest) darkest = v;
        if (v < 160) dark++;
        sampled++;
      }
    }
    expect(darkest, lessThan(60),
        reason: 'the darkest ink on the sheet is $darkest of 255: a pale sheet');
    expect(dark / sampled, greaterThan(0.0008),
        reason: 'only ${(100 * dark / sampled).toStringAsFixed(3)}% of the '
            'sheet carries ink');
  });
}
