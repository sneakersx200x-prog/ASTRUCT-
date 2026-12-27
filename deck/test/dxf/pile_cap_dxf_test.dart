import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

import 'dxf_guard.dart';

// The pile cap DXF against the cap the engine designed: every pile is drawn at
// the position the design holds, and the size and thickness are its own.
void main() {
  test('the pile cap DXF carries the design it was drawn from', () {
    // The grades are the test's own: this tree's engine refuses to design a cap
    // with no f_cu and no f_y, where the old one stood 30/400 in for them.
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final doc = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 23),
    ).build();
    final text = doc.toDxf();

    final out = Directory('/tmp/astruct-dxf');
    if (!out.existsSync()) out.createSync(recursive: true);
    File('${out.path}/pilecap-PC1.dxf').writeAsStringSync(text);

    expect(text.contains('outline'), isTrue);
    expect(text.contains(r'$INSUNITS'), isTrue);
    expect(text.contains(design.i.lengthMm.toStringAsFixed(0)), isTrue);
    expect(text.contains(design.i.thicknessMm.toStringAsFixed(0)), isTrue);
    expect(text.contains(design.spacingX.toStringAsFixed(0)), isTrue);

    // One circle per pile, plus the piles in the section.
    final circles = text.split('\n').where((l) => l == 'CIRCLE').length;
    expect(circles, greaterThanOrEqualTo(design.i.pileCount));
  });

  test('the drawing measures itself with its labels in, not its lines only', () {
    // The lines are not the drawing: the notes sit under the section and the
    // titles sit beside it, so a reader that measures the geometry alone cuts
    // them off. Every text box has to fall inside what the geometry measures.
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final text = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 23),
    ).build().toDxf();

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

  test('the plan draws the mat the call prints, between the covers', () {
    // Seventy-five bars at 68 over five metres is a black block at any print
    // size, so the plan shows every third one and says so - but the mat it shows
    // still has to be the mat the call states: the same count, the same pitch,
    // and both ends half a diameter inside their cover.
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build().toDxf();

    final half = design.i.bottomBarMm / 2;
    final cover = design.i.coverMm;
    final width = design.i.widthMm;
    final bars = readDxf(dxf)
        .lines
        .where((l) => l.layer == 'mainSteel')
        .where((l) => (l.y1 - l.y2).abs() < 0.5 && (l.x2 - l.x1).abs() > 1000)
        .where((l) => l.y1 > 0 && l.y1 < width)
        .map((l) => l.y1)
        .toList()
      ..sort();
    expect(bars, isNotEmpty);
    expect(bars.first, closeTo(cover + half, 0.01));
    expect(bars.last, closeTo(width - cover - half, 0.01));
    expect(bars.first + bars.last, closeTo(width, 0.01),
        reason: 'the mat is symmetric about the centre line');
    expect(bars.length, lessThan(design.barsX),
        reason: 'a five-metre mat is not drawn bar by bar at this scale');
    expect(dxf, contains('of ${design.barsX} drawn at 1:50'));
  });

  test('the column stands beside the plan, not hung from its foot', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    // The drawing as a view: the plate draws the border and the block itself.
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build(sheet: false).toDxf();

    final d = readDxf(dxf);
    final l = design.i.lengthMm;
    final w = design.i.widthMm;
    // The column of section, call lines and title is everything drawn right of
    // the plan. Hung from the plan's foot it ran past the foot of the plan and
    // left a band of white the width of the sheet under it, which a reader takes
    // for a view that is missing.
    var top = -1e9, bottom = 1e9;
    for (final line in d.lines.where((x) => x.x1 > l + 200 && x.x2 > l + 200)) {
      for (final y in [line.y1, line.y2]) {
        if (y > top) top = y;
        if (y < bottom) bottom = y;
      }
    }
    for (final text in d.texts.where((x) => x.x > l + 200)) {
      if (text.y > top) top = text.y;
      if (text.y < bottom) bottom = text.y;
    }
    expect(top - bottom, greaterThan(w / 2),
        reason: 'the column was measured, not the plan edge');

    // Inside the plan's own height, and standing beside it: the plan is the
    // tallest thing on the view, so a column that reaches past it is a column
    // that pushed the plan up and left the white band.
    expect(top, lessThanOrEqualTo(w + 900));
    expect(bottom, greaterThanOrEqualTo(-1500));
    expect((top + bottom) / 2, closeTo(w / 2, 900),
        reason: 'the column is centred on the plan, not standing on its foot');
  });
}
