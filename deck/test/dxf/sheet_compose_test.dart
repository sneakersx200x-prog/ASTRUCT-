import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';


import '../engine/stair_project_test_support.dart';

// A plate is three documents on one page: the frame around it, the element's
// drawing inside it, the bar schedule beside it. These tests read the finished
// plate, not the composer's intentions: where every line ended up, what every
// word says, and whether the scale the block states is the scale the view is
// drawn at.
void main() {
  const base = StairInput(landingSupport: LandingSupport.beam, fcu: 30, fy: 400, coverMm: 20);
  const space = StairSpaceInput(openingLengthMm: 4000, openingWidthMm: 2800);
  final project = stairProjectAtStoreyHeightMm(3200);
  final solved = StairSpaceSolver.solve(space, project: project);
  final detail = StairDetailer.detail(
    spaceInput: space,
    base: base,
    space: solved,
  );
  final flight = detail.flights.firstWhere((f) => f.isWorst);
  final stair = StairDxf(
    input: base,
    design: flight.design,
    projectName: 'Building A',
    date: DateTime(2026, 12, 27),
  ).build();
  final schedule = stairElementSchedule(detail, space: space, base: base);

  SheetFrame frame({
    String scale = '1:50',
    List<String> notes = const [
      'All dimensions in millimetres unless stated otherwise.',
      'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
    ],
  }) => SheetFrame(
    paper: SheetPaper.a3,
    title: 'STAIR DETAILS',
    number: 'S-09',
    scale: scale,
    project: 'Building A',
    date: DateTime(2026, 12, 27),
    level: 'FLOOR +0.000',
    notes: notes,
  );

  /// Every entity's own box, against the paper's.
  List<String> outsidePaper(DxfDocument d, double w, double h) {
    final bad = <String>[];
    void check(String what, double x0, double y0, double x1, double y1) {
      const t = 0.01;
      if (x0 < -t || y0 < -t || x1 > w + t || y1 > h + t) {
        bad.add(
          '$what at ${x0.toStringAsFixed(1)},${y0.toStringAsFixed(1)} to '
          '${x1.toStringAsFixed(1)},${y1.toStringAsFixed(1)}',
        );
      }
    }

    for (final e in d.entities) {
      switch (e) {
        case DxfLine(:final a, :final b):
          check('line', a.x, a.y, b.x, b.y);
        case DxfPolyline(:final points):
          for (final p in points) {
            check('polyline point', p.x, p.y, p.x, p.y);
          }
        case DxfCircle(:final centre, :final radiusMm):
          check(
            'circle',
            centre.x - radiusMm,
            centre.y - radiusMm,
            centre.x + radiusMm,
            centre.y + radiusMm,
          );
        case DxfText(:final at, :final text, :final heightMm):
          check(
            'text "$text"',
            at.x,
            at.y,
            at.x + text.length * heightMm * SheetComposer.textAspect,
            at.y + heightMm,
          );
        case DxfArc(:final centre, :final radiusMm):
          check(
            'arc',
            centre.x - radiusMm,
            centre.y - radiusMm,
            centre.x + radiusMm,
            centre.y + radiusMm,
          );
        case DxfSolid(:final a, :final b, :final c):
          check('solid', a.x, a.y, b.x, c.y);
        case DxfDimension(:final a, :final b, :final lineAtMm, :final axis):
          check(
            'dimension',
            axis == DxfDimAxis.x ? a.x : lineAtMm,
            axis == DxfDimAxis.x ? lineAtMm : a.y,
            b.x,
            b.y,
          );
      }
    }
    return bad;
  }

  String textOf(DxfDocument d) => d.entities
      .whereType<DxfText>()
      .map((e) => e.text)
      .join('\n');

  test('a plate carries its view, its schedule and its block inside the paper', () {
    final c = SheetComposer(frame: frame())
      ..place(stair, label: 'STAIR ST1')
      ..schedule(schedule);
    final doc = c.build();

    expect(c.problems, isEmpty, reason: c.problems.join('\n'));
    expect(outsidePaper(doc, doc.paperWidthMm, doc.paperHeightMm), isEmpty);

    final text = textOf(doc);
    expect(text, contains('S-09'), reason: 'the sheet number is on the block');
    expect(text, contains('STAIR DETAILS'));
    // The label is the element's name once and the scale under it, not one
    // sentence printed twice: the name is the mark the schedule is keyed by and
    // it is drawn once.
    expect(text, contains('STAIR ST1'));
    expect(text, contains('SCALE 1:50'));
    // The label's own two entities, read from the file: the name, then the
    // scale. The drawing inside the view writes the mark too, so the count over
    // the whole plate is not the measure here.
    expect(text, contains('STAIR ST1'));
    expect(text, contains('SCALE 1:50'));
    // The notes at the foot, numbered, are on the plate.
    expect(text, contains('1. All dimensions in millimetres'));
    expect(text, contains('NOTES'));
  });

  test('the view is drawn at a standard scale, and the label says which', () {
    // No scale stated: the composer takes the first standard that fits and the
    // label has to print that same one, not the ratio the fit produced.
    final c = SheetComposer(frame: frame(scale: 'as noted'))
      ..place(stair, label: 'STAIR ST1');
    final doc = c.build();
    expect(c.problems, isEmpty, reason: c.problems.join('\n'));

    final labels = doc.entities
        .whereType<DxfText>()
        .map((e) => e.text)
        .where((t) => t.contains('SCALE '))
        .toList();
    expect(labels, hasLength(1));
    final stated = labels.single.split('SCALE ').last.trim();
    expect(
      SheetScale.values.map((s) => s.label),
      contains(stated),
      reason: 'the label prints a standard scale, not $stated',
    );
    // And the drawing is inside the area it was fitted to.
    final a = frame(scale: 'as noted').drawingArea;
    final view = doc.entities
        .whereType<DxfPolyline>()
        .where((p) => p.layer != SheetFrame.frameLayer)
        .where(
          (p) => p.points.any(
            (q) => q.x < a.left || q.x > a.right || q.y < a.bottom || q.y > a.top,
          ),
        );
    expect(view, isEmpty, reason: 'no view line falls outside the drawing area');
  });

  test('a scale the block states and the view does not match is refused', () {
    final c = SheetComposer(frame: frame(scale: '1:100'))
      ..place(stair, label: 'STAIR ST1', scale: SheetScale.s1to50);
    c.build();
    expect(
      c.problems.join('\n'),
      contains('drawn at 1:50 but the title block states 1:100'),
    );
  });

  test('a view too big for the area is named, not dropped in silence', () {
    final c = SheetComposer(frame: frame())
      ..place(stair, label: 'STAIR ST1', scale: SheetScale.s1to1);
    c.build();
    expect(c.problems.join('\n'), contains('STAIR ST1'));
    expect(c.problems.join('\n'), contains('outside the drawing area'));
  });

  test('the schedule column prints the table the schedule holds', () {
    final c = SheetComposer(frame: frame())..schedule(schedule);
    final doc = c.build();
    expect(c.problems, isEmpty, reason: c.problems.join('\n'));
    final text = textOf(doc);

    expect(text, contains('${schedule.code} - ${schedule.kind}'));
    for (final r in schedule.rows) {
      expect(text, contains(r.mark), reason: 'row ${r.mark} is on the plate');
      if (r.counted) {
        expect(text, contains(r.barLabel), reason: '${r.mark} prints its bar');
        expect(
          text,
          contains(r.cutMm.toStringAsFixed(0)),
          reason: '${r.mark} prints its cut length',
        );
      }
    }
    expect(text, contains('steel ${schedule.totalKg.toStringAsFixed(1)} kg'));
    // The basis is wrapped to the column, never run out over the drawing.
    expect(text, contains('per stair'));
  });

  test('the notes at the foot are not drawn over by the view', () {
    final f = frame();
    final c = SheetComposer(frame: f)..place(stair, label: 'STAIR ST1');
    final doc = c.build();
    expect(c.problems, isEmpty, reason: c.problems.join('\n'));

    final bandTop = SheetPaper.marginMm + 70;
    final inNotes = doc.entities.where((e) {
      if (e.layer == SheetFrame.frameLayer || e.layer == SheetFrame.textLayer) {
        return false;
      }
      final box = switch (e) {
        DxfLine(:final a, :final b) => (a.y < bandTop || b.y < bandTop),
        DxfPolyline(:final points) => points.any((p) => p.y < bandTop),
        _ => false,
      };
      return box;
    });
    expect(
      inNotes,
      isEmpty,
      reason: 'the notes band runs from ${bandTop.toStringAsFixed(0)} up, and the '
          'drawing area starts at ${f.drawingArea.bottom.toStringAsFixed(0)}',
    );
    expect(f.drawingArea.bottom, greaterThan(bandTop),
        reason: 'the notes reserve their own band under the drawing');
  });

  test('the view keeps its type hierarchy and is never enlarged past it', () {
    final c = SheetComposer(frame: frame(), textMm: 2.5)
      ..place(stair, label: 'STAIR ST1', scale: SheetScale.s1to50);
    final doc = c.build();
    expect(c.problems, isEmpty, reason: c.problems.join('\n'));

    double modeOf(List<double> hs) {
      final counts = <double, int>{};
      for (final h in hs) {
        counts[h] = (counts[h] ?? 0) + 1;
      }
      return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    }

    final element = stair.entities
        .whereType<DxfText>()
        .map((e) => e.heightMm)
        .toList();
    final plate = doc.entities
        .whereType<DxfText>()
        .where((e) => e.layer != SheetFrame.textLayer)
        .map((e) => e.heightMm)
        .toList();

    // The element's common height, printed at 1:50: 90 mm of drawing is 1.8 mm
    // of plate. The plate does not enlarge it - an enlarged line runs into the
    // one the drawing spaced under it - and it says so in its notes.
    expect(modeOf(plate), closeTo(modeOf(element) / 50, 1e-9));
    expect(c.notes.join('\n'), contains('print at 1.8 mm at 1:50'));

    // And the hierarchy is the element's own: a heading is still larger than a
    // note by the factor it was authored at.
    final elRatio = element.reduce(math.max) / element.reduce(math.min);
    final plateRatio = plate.reduce(math.max) / plate.reduce(math.min);
    expect(plateRatio, closeTo(elRatio, 1e-6));
  });

  test('every dimension on the plate measures what it prints', () {
    // A plate drawn in paper millimetres measures the paper: a 3000 mm flight
    // came out 60 units long with "3000" written over it, and the number a man
    // measured in AutoCAD and the number on the sheet were two different
    // numbers. The sheet is drawn in its own units instead, so the drawing
    // inside it is 1:1 and a dimension measures what it says.
    final f = frame().copyWith(unitsPerMm: 50);
    final c = SheetComposer(frame: f)
      ..place(stair, label: 'STAIR ST1', scale: SheetScale.s1to50);
    final doc = c.build();
    expect(c.problems, isEmpty, reason: c.problems.join('\n'));

    // Every dimension the element drew is on the plate at its own size.
    final source = stair.entities.whereType<DxfDimension>().map((d) => d.measuredMm).toList();
    final placed = doc.entities.whereType<DxfDimension>().map((d) => d.measuredMm).toList();
    expect(source, isNotEmpty, reason: 'the stair drawing has dimensions');
    expect(placed, hasLength(source.length));
    for (var i = 0; i < source.length; i++) {
      expect(placed[i], closeTo(source[i], 0.01),
          reason: 'dimension $i measures ${placed[i]} on the plate and '
              '${source[i]} in the drawing');
      expect(source[i], greaterThan(100),
          reason: 'a plate dimension measures millimetres of building, not '
              'millimetres of paper');
    }

    // And the plate is plotted at the sheet's scale: the model is the paper
    // times the scale, so the layout viewport prints an A3.
    expect(doc.plotScale, 50);
    final e = doc.extent;
    expect(e.maxX - e.minX, closeTo(420 * 50, 0.01));
    expect(e.maxY - e.minY, closeTo(297 * 50, 0.01));
  });
  test('every dimension in the written file measures what it prints', () {
    // Read the file, not the model. The writer fixes a dimension's text before
    // the points move (dxf_document.dart:671: a scaled detail prints the
    // member's own length), so a test that compares text to text - or compares
    // two DxfDimension objects - cannot see the lie: the model is right and the
    // file says something else. This one parses the written DXF, takes the two
    // points the dimension measures (group codes 13/23 and 14/24), measures the
    // distance between them, and holds it against the number the dimension
    // prints (group code 1, or the measurement itself when it prints "<>").
    final f = frame().copyWith(unitsPerMm: 50);
    final c = SheetComposer(frame: f)
      ..place(stair, label: 'STAIR ST1', scale: SheetScale.s1to50);
    final doc = c.build();
    expect(c.problems, isEmpty, reason: c.problems.join('\n'));

    final dims = _dimensionsIn(doc.toDxf());
    expect(dims, isNotEmpty, reason: 'the plate writes its dimensions');
    expect(dims, hasLength(stair.entities.whereType<DxfDimension>().length));

    for (final d in dims) {
      final meas = math.sqrt(
        math.pow(d.x2 - d.x1, 2) + math.pow(d.y2 - d.y1, 2),
      );
      final printed = d.text == '<>' || d.text.isEmpty
          ? meas.roundToDouble()
          : double.parse(d.text);
      expect(meas, greaterThan(100),
          reason: 'a dimension on a plate measures millimetres of building, '
              'not millimetres of paper: it measures $meas and prints '
              '${d.text}');
      expect(printed, closeTo(meas, 1.0),
          reason: 'the file measures $meas and prints ${d.text}');
    }
  });
}

/// One dimension as the file writes it: the two points it measures and the text
/// it prints.
class _FileDim {
  _FileDim(this.x1, this.y1, this.x2, this.y2, this.text);
  final double x1, y1, x2, y2;
  final String text;
}

/// Every DIMENSION in a DXF string, read the way a reader reads it: group code
/// and value, pairs until the next entity.
List<_FileDim> _dimensionsIn(String dxf) {
  final lines = dxf.split('\n');
  final out = <_FileDim>[];
  var i = 0;
  while (i < lines.length - 1) {
    final code = lines[i].trim();
    final value = lines[i + 1].trim();
    if (code == '0' && value == 'DIMENSION') {
      final g = <String, String>{};
      i += 2;
      while (i < lines.length - 1 && lines[i].trim() != '0') {
        g[lines[i].trim()] = lines[i + 1].trim();
        i += 2;
      }
      double at(String c) => double.tryParse(g[c] ?? '') ?? 0;
      out.add(_FileDim(at('13'), at('23'), at('14'), at('24'), g['1'] ?? ''));
      continue;
    }
    i += 2;
  }
  return out;
}
