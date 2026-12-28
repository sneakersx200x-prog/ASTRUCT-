// The stair views, drawn end to end: the engine designs the stair, the geometry
// builds the five views, and this paints each one and looks at the pixels.
//
// The claim being tested is the one the sheet makes: a drawing carries the
// numbers it was drawn for. So the waist, the cover and the bar on the drawing
// are read back against the design that produced them, and the picture is
// checked for ink - a view that paints nothing is a blank card with a title on
// it, which reads as a stair with no steel.
//
// The faces are registered the way the deck's own render test registers them,
// because a label drawn with no face is a row of boxes: the boxes prove the
// word was drawn, not that it can be read.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/covers/stair_cover.dart';
import 'package:astruct/painters/drawing_scale.dart';
import 'package:astruct/painters/stair_view_painter.dart';
import 'package:astruct/theme/tokens.dart';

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

/// The cover comes from the cover engine, not from a number typed into a test:
/// a fixture cover is a second opinion about the same drawing, and the two
/// drift. The durability and fire tables decide it, and the drawing prints what
/// they decided.
final StairCover _cover = StairCover.forStair(const CoverInputs());

StairInput get _base =>
    StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: _cover.mm);

StairSheets _sheets([StairSpaceInput space = const StairSpaceInput()]) {
  final StairDetail detail = StairDetailer.detail(
    spaceInput: space,
    base: _base,
    space: StairSpaceSolver.solve(space, project: _project()),
  );
  return StairDrawing.sheets(detail);
}

StairDetail _detail([StairSpaceInput space = const StairSpaceInput()]) =>
    StairDetailer.detail(
      spaceInput: space,
      base: _base,
      space: StairSpaceSolver.solve(space, project: _project()),
    );

const double _w = 900, _h = 620;

Future<ui.Image> _paint(StairView v) async {
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas canvas = Canvas(rec);
  final AppTokens t = AppTokens.dark;
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, _w, _h),
    Paint()..color = t.surfaceAlt,
  );
  StairViewPainter(
    view: v,
    t: t,
    labelStyle: const TextStyle(
      fontFamily: 'Inter',
      fontFamilyFallback: <String>['IBM Plex Sans Arabic'],
    ),
    ground: t.surfaceAlt,
  ).paint(canvas, const Size(_w, _h));
  return rec.endRecording().toImage(_w.round(), _h.round());
}

/// How much of the picture is ink: pixels that are not the ground.
Future<double> _ink(StairView v) async {
  final ui.Image img = await _paint(v);
  final ByteData? bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final Uint8List bytes = bd!.buffer.asUint8List();
  final int ground = AppTokens.dark.surfaceAlt.toARGB32();
  var ink = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    final int argb =
        (bytes[i + 3] << 24) | (bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2];
    if (argb != ground) ink++;
  }
  return ink / (bytes.length / 4);
}

Future<Uint8List> _bytes(StairView v) async {
  final ui.Image img = await _paint(v);
  final ByteData? bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  return bd!.buffer.asUint8List();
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
  setUpAll(_loadFonts);

  test('every view paints ink, not a blank card', () async {
    final StairSheets s = _sheets();
    for (final StairView v in s.all) {
      final double ink = await _ink(v);
      expect(ink, greaterThan(0.004), reason: '${v.title}: ${ink * 100}% ink');
    }
  });

  test('the plan carries the run it was drawn for', () async {
    const StairSpaceInput space = StairSpaceInput();
    final StairSpaceResult r = StairSpaceSolver.solve(space, project: _project());
    final StairView plan = _sheets(space).plan;
    final String runM = (r.flightRunMm / 1000).toStringAsFixed(2);
    expect(plan.dims.map((SheetDim d) => d.text), contains('$runM m'));
    // And the number is on the drawing, not only in the geometry: the plan
    // paints and the label is inside the box.
    expect(await _ink(plan), greaterThan(0.004));
  });

  test('the side view names the waist and the cover of the design', () {
    const StairSpaceInput space = StairSpaceInput();
    final StairDetail d = _detail(space);
    final StairView side = StairDrawing.sheets(d).side;
    final String all = side.texts.map((SheetText t) => t.text).join(' | ');
    expect(all, contains('${d.waistMm.round()}'));
    expect(all, contains('${d.coverMm.round()}'));
    // And the cover the drawing prints is the one the cover engine chose, not
    // a number the test typed: the same engine the screen reads.
    expect(d.coverMm, _cover.mm);
  });

  test('the bars on the section are drawn at the diameter the design chose',
      () {
    final StairDetail d = _detail();
    final StairView section = StairDrawing.sheets(d).section;
    expect(section.circles, isNotEmpty);
    expect(
      section.circles.map((SheetCircle c) => c.diaMm.round()),
      contains(d.barDiaMm.round()),
    );
  });

  test('two different stairs do not paint the same picture', () async {
    final Uint8List a = await _bytes(
      _sheets(const StairSpaceInput()).side,
    );
    final Uint8List b = await _bytes(
      _sheets(
        const StairSpaceInput(openingLengthMm: 5500, openingWidthMm: 1300),
      ).side,
    );
    var differing = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) differing++;
    }
    expect(differing, greaterThan(1000));
  });

  test('a view with nothing in it draws its note, not a blank frame', () async {
    // The geometry comes back empty with a note saying why when the stair has no
    // steel to draw. An empty frame would read as a stair with no steel; the
    // note is the whole drawing.
    const StairView blank = StairView(
      title: 'SECTION',
      segs: <SheetSeg>[],
      texts: <SheetText>[],
      arrows: <SheetArrow>[],
      dims: <SheetDim>[],
      widthMm: 1000,
      heightMm: 400,
      note: 'No grade entered: nothing was designed, so there is no bar to draw.',
      direction: 0,
    );
    expect(await _ink(blank), greaterThan(0.0005));
  });

  test('on an A3 sheet every size is a millimetre, and never under the floor',
      () async {
    // The drawing is plotted at 300 dpi on A3, and then read: a text under
    // 2.5 mm and a line under 0.18 mm do not survive the plot, and a painter
    // that writes pixels cannot know that. The scale is the sheet's.
    final DrawingScale sheet = DrawingScale.forSheet(
      widthMm: DrawingScale.a3WidthMm,
      px: DrawingScale.pxForMm(DrawingScale.a3WidthMm),
    );
    expect(sheet.pxPerMm, closeTo(DrawingScale.printDpi / 25.4, 1e-9));

    for (final StairView v in _sheets().all) {
      final ui.PictureRecorder rec = ui.PictureRecorder();
      final Canvas canvas = Canvas(rec);
      final StairViewPainter p = StairViewPainter(
        view: v,
        t: AppTokens.dark,
        paper: sheet,
        labelStyle: const TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: <String>['IBM Plex Sans Arabic'],
        ),
      );
      p.paint(
        canvas,
        Size(
          DrawingScale.pxForMm(DrawingScale.a3WidthMm),
          DrawingScale.pxForMm(DrawingScale.a3HeightMm),
        ),
      );
      expect(p.paintedTextPx, isNotEmpty, reason: v.title);
      for (final double px in p.paintedTextPx) {
        expect(
          px / sheet.pxPerMm,
          greaterThanOrEqualTo(DrawingScale.minTextMm - 1e-9),
          reason: '${v.title}: a label under 2.5 mm on paper',
        );
      }
      for (final double px in p.paintedStrokePx) {
        expect(
          px / sheet.pxPerMm,
          greaterThanOrEqualTo(DrawingScale.minStrokeMm - 1e-9),
          reason: '${v.title}: a line thinner than 0.18 mm',
        );
      }
    }
  });

  test('the sheet and the screen take their sizes from one place', () {
    // Two sheets, two pixel widths, the same millimetres: the sizes are the
    // paper's, not the device's.
    final DrawingScale a3 = DrawingScale.forSheet(
      widthMm: DrawingScale.a3WidthMm,
      px: DrawingScale.pxForMm(DrawingScale.a3WidthMm),
    );
    final DrawingScale half = DrawingScale.forSheet(
      widthMm: DrawingScale.a3WidthMm,
      px: DrawingScale.pxForMm(DrawingScale.a3WidthMm) / 2,
    );
    expect(a3.px(DrawingScale.minTextMm) / a3.pxPerMm, closeTo(2.5, 1e-12));
    expect(half.px(DrawingScale.minTextMm) / half.pxPerMm, closeTo(2.5, 1e-12));
    // And the points the report draws in are the same millimetres.
    expect(DrawingScale.pt(DrawingScale.minTextMm) * 25.4 / 72, closeTo(2.5, 1e-12));
    expect(DrawingScale.mmOfPt(6), lessThan(DrawingScale.minTextMm));
  });

  test('every label lands inside the sheet, ten millimetres off the trim',
      () async {
    // The class of defect, not one drawing: a label clamped by its anchor
    // printed `PLAN` with its top edge ten millimetres from the trim and the
    // rest of it off the paper, because the text hangs above its anchor. The
    // box is what has to be inside the sheet, so the box is what is checked.
    final DrawingScale sheet = DrawingScale.forSheet(
      widthMm: DrawingScale.a3WidthMm,
      px: DrawingScale.pxForMm(DrawingScale.a3WidthMm),
    );
    final double w = DrawingScale.pxForMm(DrawingScale.a3WidthMm);
    final double h = DrawingScale.pxForMm(DrawingScale.a3HeightMm);
    final double edge = sheet.px(10);

    for (final StairView v in _sheets().all) {
      final StairViewPainter p = StairViewPainter(
        view: v,
        t: AppTokens.dark,
        paper: sheet,
        labelStyle: const TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: <String>['IBM Plex Sans Arabic'],
        ),
      );
      p.paint(Canvas(ui.PictureRecorder()), Size(w, h));
      expect(p.paintedLabelRects, isNotEmpty, reason: v.title);
      for (final Rect r in p.paintedLabelRects) {
        expect(r.left, greaterThanOrEqualTo(edge - 1e-6), reason: v.title);
        expect(r.top, greaterThanOrEqualTo(edge - 1e-6), reason: v.title);
        expect(r.right, lessThanOrEqualTo(w - edge + 1e-6), reason: v.title);
        expect(r.bottom, lessThanOrEqualTo(h - edge + 1e-6), reason: v.title);
      }
    }
  });
}
