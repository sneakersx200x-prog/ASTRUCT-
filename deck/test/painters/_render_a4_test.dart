// Scratch render: the five views, each on its own A4 at 300 dpi.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show FontLoader;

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
import '../support/out.dart';

Project _project() => Project(
  name: 'sample',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{'storeyHeightM': 3.0},
  },
);

StairSheets _sheets() {
  const StairSpaceInput space = StairSpaceInput();
  final StairDetail d = StairDetailer.detail(
    spaceInput: space,
    base: const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20),
    space: StairSpaceSolver.solve(space, project: _project()),
  );
  return StairDrawing.sheets(d);
}

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(
          Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())),
        );
      }
    }
    await l.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);
  test('render', () async {
    final StairSheets sheets = _sheets();
    var n = 0;
    for (final StairView v in sheets.all) {
      n++;
      final StairSheetPaper paper = StairSheetPainter.paperFor(
        v,
        labelStyle: const TextStyle(fontFamily: 'Roboto'),
      );
      final double w = paper.widthMm, h = paper.heightMm;
      final double px = DrawingScale.pxForMm(w);
      final double py = DrawingScale.pxForMm(h);
      final StairSheetPainter sheet = StairSheetPainter(
        sheets: sheets,
        t: AppTokens.light,
        rows: <List<String>>[<String>[v.title]],
        paperWidthMm: w,
        paperHeightMm: h,
        fitScale: true,
        title: SheetTitle(
          project: 'ASTRUCT - sample',
          sheetNumber: n,
          sheetCount: sheets.all.length,
          date: '2026-12-27',
          scales: paper.scale.label,
        ),
        labelStyle: const TextStyle(fontFamily: 'Roboto'),
      );
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas canvas = Canvas(rec);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, px, py),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      sheet.paint(canvas, Size(px, py));
      final ui.Image img = await rec.endRecording().toImage(
        px.round(),
        py.round(),
      );
      final ByteData? png = await img.toByteData(format: ui.ImageByteFormat.png);
      outputFile('a4-view-$n.png').writeAsBytesSync(png!.buffer.asUint8List());
      // ignore: avoid_print
      print('view $n ${v.title}: paper ${paper} '
          '${sheet.layout(w).single.scale.label} '
          'cell ${sheet.layout(w).single.widthMm} x ${sheet.layout(w).single.heightMm} '
          'lost=${sheet.lostDims} omitted=${sheet.omittedLine}');
    }
  });
}

String sheet0Scale(StairSheets s, StairView v) => '';
