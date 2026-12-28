import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/bar_spacing.dart';
import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/dxf/combined_footing_dxf.dart';

import 'dxf_guard.dart';

// The combined footing sheet: the engine's numbers, the plan and the section,
// and a bar call that carries at least the area it was made for.
void main() {
  final design = CombinedFootingDesign.tryFrom(
    const CombinedFootingInput(eSoilKnm2: 20000, dead1Kn: null, dead2Kn: null, qAllKnm2: 200, fcu: 30, fy: 400),
  )!;
  final doc = CombinedFootingDxf(
    design: design,
    projectName: 'Test project',
    date: DateTime(2026, 12, 23),
  ).build();
  final text = doc.toDxf();

  test('the sheet carries the engine geometry', () {
    expect(text, contains(design.lengthMm.toStringAsFixed(0)));
    expect(text, contains(design.a1Mm.toStringAsFixed(0)));
    expect(text, contains(design.a2Mm.toStringAsFixed(0)));
    expect(text, contains(design.barsLongitudinal.toString()));
    expect(text, contains(design.barSpacingMm.toStringAsFixed(0)));
  });

  test('the longitudinal call is the engine count and spacing', () {
    final provided = design.barsLongitudinal * barAreaMm2(design.i.bottomBarMm);
    expect(
      provided + 1e-6,
      greaterThanOrEqualTo(design.asAdoptedMm2),
      reason: 'the engine counts the bars up, so the count provides the area',
    );
    // The sheet prints the count and then the diameter symbol: commit 8ee2019c
    // changed every sheet from "phi" to "Ø" and left this line asserting the
    // old word, so the test failed on a sheet that was right. The count is the
    // claim; the symbol is what the sheet prints.
    expect(text, contains('${design.barsLongitudinal} Ø'));
  });

  test('the transverse call provides what the engine asked for', () {
    final spacing = spacingFor(
      design.asTransverseAdoptedPerM,
      design.i.bottomBarMm,
      capMm: 300,
      grid: BarGrid.setout25,
    );
    final provided = providedMm2PerM(design.i.bottomBarMm, spacing);
    expect(
      provided + 1e-6,
      greaterThanOrEqualTo(design.asTransverseAdoptedPerM),
      reason:
          'phi ${design.i.bottomBarMm} @ $spacing provides $provided '
          'for ${design.asTransverseAdoptedPerM}',
    );
    expect(text, contains('@ ${spacing.toStringAsFixed(0)} c/c'));
  });


  test('the drawing measures itself with its labels in, not its lines only', () {
    // The lines are not the drawing: the notes sit under the section and the
    // plan's title sits above it, and a reader that measures the geometry alone
    // cuts them off. Every text box has to fall inside what the geometry
    // measures, measured the way a consumer measures it.
    final pairs = dxfPairs(text);
    var l = double.infinity, b = double.infinity;
    var r = -double.infinity, top = -double.infinity;
    void add(double x, double y) {
      if (x < l) l = x;
      if (y < b) b = y;
      if (x > r) r = x;
      if (y > top) top = y;
    }

    var i = 0;
    while (i < pairs.length) {
      if (pairs[i].$1 != 0) {
        i++;
        continue;
      }
      final kind = pairs[i].$2.trim();
      var j = i + 1;
      final codes = <int, List<String>>{};
      while (j < pairs.length && pairs[j].$1 != 0) {
        codes.putIfAbsent(pairs[j].$1, () => []).add(pairs[j].$2.trim());
        j++;
      }
      if (kind == 'LINE') {
        add(double.parse(codes[10]![0]), double.parse(codes[20]![0]));
        add(double.parse(codes[11]![0]), double.parse(codes[21]![0]));
      }
      if (kind == 'LWPOLYLINE') {
        final xs = codes[10] ?? const <String>[];
        final ys = codes[20] ?? const <String>[];
        for (var k = 0; k < xs.length && k < ys.length; k++) {
          add(double.parse(xs[k]), double.parse(ys[k]));
        }
      }
      i = j;
    }

    for (final label in readDxf(text).texts) {
      final box = label.box;
      expect(
        box.l >= l && box.r <= r && box.b >= b && box.t <= top,
        isTrue,
        reason:
            'text "${label.text}" at (${label.x.round()},${label.y.round()}) '
            'measures (${box.l.round()}..${box.r.round()}, '
            '${box.b.round()}..${box.t.round()}) and the drawing measures '
            '(${l.round()}..${r.round()}, ${b.round()}..${top.round()})',
      );
    }
  });

  test('the footing sheet passes the guard', () {
    final problems = sheetProblems(text, name: 'combined footing');
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('the footing sheet is a whole file, written for the eye', () {
    expect(text, contains('AC1021'));
    expect(text, contains('EOF'));
    final dir = Directory('/tmp/astruct-dxf');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/combined-footing.dxf').writeAsStringSync(text);
  });

  test('the plan draws the mat the call prints, between the covers', () {
    // The sheet printed "15 at 132" and drew fourteen bars, starting at one
    // cover and stopping short of the other: the call came from the engine and
    // the plan from a loop that stepped until it ran out of width. One layout
    // now answers both, so this holds the three things together - the count the
    // call states, the bars on the plan, and the two covers.
    final doc = CombinedFootingDxf(
      design: design,
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build();
    final dxf = doc.toDxf();
    final drawn = readDxf(dxf);
    final bars = drawn.lines
        .where((l) => l.layer == 'mainSteel')
        .where((l) => (l.y1 - l.y2).abs() < 0.5 && (l.x2 - l.x1).abs() > 1000)
        // The plan only: the section below it draws one long bar of its own,
        // and a bar counted there is a bar counted twice.
        .where((l) => l.y1 > 0 && l.y1 < design.i.widthMm)
        .toList();
    expect(bars, isNotEmpty);

    final half = design.i.bottomBarMm / 2;
    final ys = bars.map((l) => l.y1).toList()..sort();
    expect(ys.first, closeTo(design.i.coverMm + half, 0.01),
        reason: 'the first bar is half a diameter inside the cover');
    expect(ys.last, closeTo(design.i.widthMm - design.i.coverMm - half, 0.01),
        reason: 'the last bar is half a diameter inside the far cover');
    expect(ys.first + ys.last, closeTo(design.i.widthMm, 0.01),
        reason: 'the mat is symmetric about the centre line');

    // The call states the engine's count, and what the drawing shows of it.
    expect(dxf, contains('${design.barsLongitudinal} bars'));
    final every = (bars.length - 1) <= 0
        ? 1
        : ((design.barsLongitudinal - 1) / (bars.length - 1)).round();
    if (every > 1) {
      expect(dxf, contains('drawn every ${every}nd'));
    }
  });
}
