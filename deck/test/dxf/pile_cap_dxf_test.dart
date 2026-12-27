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
    // The note says how many bars are drawn, not what the drawing is scaled
    // to: the scale is the plate's, stated once in its title block. The note
    // used to print 1:50 over a plate whose title block said 1:20.
    expect(dxf, contains('of ${design.barsX} bars drawn for clarity'));
    expect(dxf, isNot(contains('1:50')),
        reason: 'the drawing states no scale of its own');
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

  /// The entities of one type in a written file, as their group codes.
  List<Map<int, String>> entitiesOf(String dxf, String type) {
    final p = dxfPairs(dxf);
    final out = <Map<int, String>>[];
    for (var i = 0; i < p.length; i++) {
      if (p[i].$1 != 0 || p[i].$2.trim() != type) continue;
      final body = <int, String>{};
      for (var j = i + 1; j < p.length && p[j].$1 != 0; j++) {
        body.putIfAbsent(p[j].$1, () => p[j].$2.trim());
      }
      out.add(body);
    }
    return out;
  }

  test('the pile is cut at the cap soffit, not hung under it', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build(sheet: false).toDxf();

    final r = design.i.pileDiameterMm / 2;
    final arcs = entitiesOf(dxf, 'ARC')
        .map((e) => (
              double.parse(e[10]!),
              double.parse(e[20]!),
              double.parse(e[40]!),
              double.parse(e[50]!),
              double.parse(e[51]!),
            ))
        .toList();

    // The piles are the arcs the cap's own size: one half each, all on the one
    // soffit, one per position along the cut and not one per pile.
    final piles = arcs.where((a) => (a.$3 - r).abs() < 0.5).toList();
    expect(piles, isNotEmpty, reason: 'the pile is drawn, cut at the soffit');
    final soffit = piles.first.$2;
    for (final a in piles) {
      expect(a.$2, closeTo(soffit, 0.5), reason: 'the cut is on the soffit');
      expect(a.$5 - a.$4, closeTo(180, 0.5), reason: 'the half below the cap');
    }
    final xs = piles.map((a) => a.$1.round()).toSet();
    expect(xs.length, piles.length, reason: 'no pile is drawn twice');

    // Nothing round hangs under that line: a full circle there is a pile
    // standing in the air.
    // The section's own half of the drawing: the plan's bar dots are circles
    // too, and they are not piles.
    final sectionX = design.i.lengthMm + 1400;
    final under = entitiesOf(dxf, 'CIRCLE')
        .map((e) => (double.parse(e[10]!), double.parse(e[20]!)))
        .where((c) => c.$1 > sectionX - 1 && c.$2 < soffit - 1)
        .toList();
    expect(under, isEmpty, reason: 'nothing round hangs under the soffit');
  });

  test('a dimension line stands off the member it measures', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build(sheet: false).toDxf();

    final sectionX = design.i.lengthMm + 1400;
    final dims = entitiesOf(dxf, 'DIMENSION');
    expect(dims, isNotEmpty);
    // The definition point sits on the dimension line. The cap's depth is
    // measured on its left edge, so its line has to stand clear of that edge:
    // a depth line on the edge reads as a member with no depth on the sheet.
    final xs = dims.map((d) => double.parse(d[10]!)).toList();
    // Clear of the member by more than an arrow is long, and near enough that
    // it reads as that member's dimension rather than a frame around the view.
    expect(xs.where((x) => x < sectionX - 250 && x > sectionX - 900), isNotEmpty,
        reason: 'the depth dimension stands out from the cap');
    // And the arrows are in the file, as filled triangles.
    expect(entitiesOf(dxf, 'SOLID').length, dims.length * 2,
        reason: 'two arrowheads on every dimension');
  });
}
