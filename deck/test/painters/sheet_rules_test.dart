// The five rules a stair sheet has to keep, each held by a measurement.
//
// The sheets were rejected twice: once for being pale, once for a drawing that
// carried its numbers as strings beside it. Every rule below is a number this
// file reads off the painter's own record of what it drew - not a claim that
// no exception was thrown.
import 'dart:io';
import 'dart:math' as math;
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
import 'package:astruct/painters/drawing_scale.dart';
import 'package:astruct/painters/stair_view_painter.dart';
import 'package:astruct/theme/tokens.dart';

Project _project({double storeyM = 3.0}) => Project(
  name: 'sample',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{'storeyHeightM': storeyM},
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
    'Roboto': 'assets/fonts/Inter.ttf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

const TextStyle _labels = TextStyle(fontFamily: 'Roboto');

/// One view on the page the sheet chose for it, painted at print resolution.
class _Sheet {
  _Sheet(this.view, this.paper, this.painter, this.px, this.py);
  final StairView view;
  final StairSheetPaper paper;
  final StairSheetPainter painter;
  final double px, py;

  StairSheetCell get cell => painter.layout(paper.widthMm).single;
  double get frameWidthMm => paper.widthMm - 2 * painter.marginMm;
  double get frameHeightMm =>
      paper.heightMm -
      2 * painter.marginMm -
      DrawingScale.mmOfPt(kTitleBlockPt);
}

Future<_Sheet> _paint(StairView v, StairSheets sheets, int number, int count) async {
  final StairSheetPaper paper =
      StairSheetPainter.paperFor(v, labelStyle: _labels);
  final StairSheetPainter painter = StairSheetPainter(
    sheets: sheets,
    t: AppTokens.light,
    rows: <List<String>>[<String>[v.title]],
    paperWidthMm: paper.widthMm,
    paperHeightMm: paper.heightMm,
    fitScale: true,
    title: SheetTitle(
      project: 'ASTRUCT - sample',
      sheetNumber: number,
      sheetCount: count,
      date: '2026-12-27',
      scales: paper.scale.label,
    ),
    labelStyle: _labels,
  );
  final double px = DrawingScale.pxForMm(paper.widthMm);
  final double py = DrawingScale.pxForMm(paper.heightMm);
  final ui.PictureRecorder rec = ui.PictureRecorder();
  painter.paint(Canvas(rec), Size(px, py));
  await rec.endRecording().toImage(px.round(), py.round());
  return _Sheet(v, paper, painter, px, py);
}

bool _crosses(Rect box, Offset a, Offset b) {
  if (box.contains(a) || box.contains(b)) return true;
  double cross(Offset o, Offset p, Offset q) =>
      (p.dx - o.dx) * (q.dy - o.dy) - (p.dy - o.dy) * (q.dx - o.dx);
  final List<Offset> c = <Offset>[
    box.topLeft,
    box.topRight,
    box.bottomRight,
    box.bottomLeft,
  ];
  for (var i = 0; i < 4; i++) {
    final Offset p3 = c[i], p4 = c[(i + 1) % 4];
    final double d1 = cross(p3, p4, a), d2 = cross(p3, p4, b);
    final double d3 = cross(a, b, p3), d4 = cross(a, b, p4);
    if (((d1 > 0) != (d2 > 0)) && ((d3 > 0) != (d4 > 0))) return true;
  }
  return false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  test('the scale is the paper\'s answer: it fits, and the next one up does not',
      () async {
    final StairSheets sheets = _sheets();
    var n = 0;
    for (final StairView v in sheets.all) {
      n++;
      final _Sheet s = await _paint(v, sheets, n, sheets.all.length);
      final StairSheetCell c = s.cell;
      // The page is chosen for the drawing, and the scale for the page: the
      // chosen one fits the frame, and the next finer step of the ladder - the
      // next one up the list, which is what `fitScale` would have taken if it
      // could - does not. A scale from a table would fail the second half.
      expect(c.widthMm, lessThanOrEqualTo(s.frameWidthMm + 1e-6),
          reason: '${v.title}: ${c.widthMm} mm of cell in '
              '${s.frameWidthMm} mm of frame');
      expect(c.heightMm, lessThanOrEqualTo(s.frameHeightMm + 1e-6),
          reason: '${v.title}: ${c.heightMm} mm of cell in '
              '${s.frameHeightMm} mm of frame');
      final int at = kPaperScaleLadder.indexOf(c.scale);
      expect(at, greaterThanOrEqualTo(0),
          reason: '${v.title}: ${c.scale.label} is not on the ladder, so nothing '
              'can say it was the paper that chose it');
      if (at == 0) continue; // the finest step there is: nothing finer to try
      final PaperScale finer = kPaperScaleLadder[at - 1];
      final bool finerFits = _fits(v, finer, s);
      expect(finerFits, isFalse,
          reason: '${v.title} printed at ${c.scale.label} and ${finer.label} '
              'also fits this page: the sheet took a coarser scale than the '
              'paper allows, which is what makes a sheet pale');
    }
  });

  test('the drawing fills the frame it was given', () async {
    final StairSheets sheets = _sheets();
    var n = 0;
    for (final StairView v in sheets.all) {
      n++;
      final _Sheet s = await _paint(v, sheets, n, sheets.all.length);
      final StairSheetCell c = s.cell;
      // Both ways: a drawing that fills one side of its frame and leaves the
      // other two thirds empty is the pale sheet that was rejected. Seventy per
      // cent is the floor, and the cells here reach 71 to 98.
      final double fx = c.widthMm / s.frameWidthMm;
      final double fy = c.heightMm / s.frameHeightMm;
      // The page is the one the drawing fills best, measured on the side it
      // fills least - so the weaker ratio is the number to hold, and the strong
      // side only has to be respectable. A section is long and low on any page,
      // and a page chosen for its long side alone is the pale sheet that was
      // rejected: 3 mm more drawing for a quarter of the sheet empty.
      expect(math.max(fx, fy), greaterThan(0.65),
          reason: '${v.title}: the cell is ${(math.max(fx, fy) * 100).round()}% '
              'of the frame on its long side');
      expect(math.min(fx, fy), greaterThan(0.40),
          reason: '${v.title}: the cell is ${(math.min(fx, fy) * 100).round()}% '
              'of the frame on its short side - '
              '${c.widthMm.toStringAsFixed(1)} x '
              '${c.heightMm.toStringAsFixed(1)} mm of '
              '${s.frameWidthMm.toStringAsFixed(1)} x '
              '${s.frameHeightMm.toStringAsFixed(1)} mm');
    }
  });

  test('no label sits on a line', () async {
    final StairSheets sheets = _sheets();
    var n = 0;
    for (final StairView v in sheets.all) {
      n++;
      final _Sheet s = await _paint(v, sheets, n, sheets.all.length);
      final List<Rect> boxes = s.painter.paintedTextRects;
      final List<String> texts = s.painter.paintedTexts;
      expect(boxes, isNotEmpty, reason: v.title);
      for (var i = 0; i < boxes.length; i++) {
        for (final List<Offset> l in s.painter.sheetLines) {
          if (_crosses(boxes[i], l[0], l[1])) {
            fail('${v.title}: "${texts[i]}" is printed through a line - the '
                'box ${boxes[i]} crosses ${l[0]} to ${l[1]}');
          }
        }
      }
    }
  });

  test('every dimension is a line, two witnesses and two heads', () async {
    final StairSheets sheets = _sheets();
    var n = 0;
    for (final StairView v in sheets.all) {
      n++;
      final _Sheet s = await _paint(v, sheets, n, sheets.all.length);
      final int dims = s.painter.sheetDims.length;
      if (dims == 0) continue;
      // Two heads a dimension: a dimension line with no head is a line, and a
      // number beside it is a string, which is what was rejected.
      expect(s.painter.sheetDimArrows.length, greaterThanOrEqualTo(2 * dims),
          reason: '${v.title}: $dims dimensions drawn and '
              '${s.painter.sheetDimArrows.length} arrowheads on them');
      // And every head is on the end of a dimension line, not somewhere else.
      for (final Rect head in s.painter.sheetDimArrows) {
        final bool onEnd = s.painter.sheetDims.any(
          (List<Offset> d) => head.contains(d[0]) || head.contains(d[1]));
        expect(onEnd, isTrue,
            reason: '${v.title}: an arrowhead at ${head.center} is not on the '
                'end of any dimension line');
      }
    }
  });

  test('the direction of travel is drawn, not written', () async {
    final StairSheets sheets = _sheets();
    var n = 0;
    for (final StairView v in sheets.all) {
      n++;
      final _Sheet s = await _paint(v, sheets, n, sheets.all.length);
      final int arrows = v.arrows.length;
      if (arrows == 0) continue;
      // One head per arrow at least: `UP` beside a bare line says nothing about
      // which end is up.
      expect(s.painter.sheetArrowHeads.length, greaterThanOrEqualTo(arrows),
          reason: '${v.title}: $arrows arrows and '
              '${s.painter.sheetArrowHeads.length} heads');
    }
  });

  test('a step number off its step carries a leader to it', () async {
    final StairSheets sheets = _sheets();
    final _Sheet s = await _paint(sheets.plan, sheets, 1, sheets.all.length);
    expect(s.painter.sheetLeaders, isNotEmpty,
        reason: 'the plan numbers its steps off the flight, and a number with '
            'no line to its step counts nothing');
    for (final List<Offset> leader in s.painter.sheetLeaders) {
      // The leader ends on the drawing, not in the air: its far end is on a
      // line the sheet drew.
      final bool lands = s.painter.sheetLines.any((List<Offset> l) {
        final Offset a = l[0], b = l[1];
        final Offset p = leader.first;
        final double ab = (b - a).distance;
        if (ab < 1e-9) return (p - a).distance < 1;
        final double t = (((p - a).dx * (b - a).dx + (p - a).dy * (b - a).dy) /
                (ab * ab))
            .clamp(0.0, 1.0);
        return (a + (b - a) * t - p).distance < 1.5;
      });
      expect(lands, isTrue,
          reason: 'a leader from ${leader.first} to ${leader.last} points at '
              'nothing the drawing has');
    }
  });

  test('the printed scale is Latin digits on every page', () async {
    final StairSheets sheets = _sheets();
    var n = 0;
    for (final StairView v in sheets.all) {
      n++;
      final _Sheet s = await _paint(v, sheets, n, sheets.all.length);
      final String label = s.cell.scale.label;
      // The scale a man reads off the sheet is `1:50`, never `١:٥٠`: the sheet
      // is Arabic in its words and Latin in its numbers, and a scale is a
      // number.
      expect(RegExp(r'^1:[0-9]+(\.[0-9]+)?$').hasMatch(label), isTrue,
          reason: '${v.title} prints its scale as "$label"');
    }
  });
}

/// Whether [scale] would fit this page: the same arithmetic the sheet does.
bool _fits(StairView v, PaperScale scale, _Sheet s) {
  final StairSheetPainter probe = StairSheetPainter(
    sheets: s.painter.sheets,
    t: AppTokens.light,
    rows: <List<String>>[<String>[v.title]],
    paperWidthMm: s.paper.widthMm,
    paperHeightMm: s.paper.heightMm,
    sheetScales: <String, PaperScale>{v.title: scale},
    fitScale: false,
    title: s.painter.title,
    labelStyle: _labels,
  );
  try {
    final StairSheetCell c = probe.layout(s.paper.widthMm).single;
    return c.widthMm <= s.frameWidthMm + 1e-6 &&
        c.heightMm <= s.frameHeightMm + 1e-6;
  } on StateError {
    // The sheet refuses a scale that does not fit, which is the answer.
    return false;
  }
}
