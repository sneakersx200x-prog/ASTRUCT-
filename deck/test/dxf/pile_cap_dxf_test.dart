import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/report/plate_page.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

import 'dxf_guard.dart';

// The pile cap DXF against the cap the engine designed: every pile is drawn at
// the position the design holds, and the size and thickness are its own.
void main() {
  test('the pile cap DXF carries the design it was drawn from', () {
    // The grades are the test's own: this tree's engine refuses to design a cap
    // with no f_cu and no f_y, where the old one stood 30/400 in for them.
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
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
    expect(circles, greaterThanOrEqualTo(design.i.pileCount!));
  });

  test('the drawing measures itself with its labels in, not its lines only', () {
    // The lines are not the drawing: the notes sit under the section and the
    // titles sit beside it, so a reader that measures the geometry alone cuts
    // them off. Every text box has to fall inside what the geometry measures.
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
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
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime.now(),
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
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    // The drawing as a view: the plate draws the border and the block itself.
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime.now(),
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

  test('the pile is a rectangle down from the soffit, not a half circle', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime.now(),
    ).build(sheet: false).toDxf();

    final r = design.i.pileDiameterMm / 2;
    final sectionX = design.i.lengthMm + 1400;
    final lines = entitiesOf(dxf, 'LINE')
        .map((e) => (
              double.parse(e[10]!),
              double.parse(e[20]!),
              double.parse(e[11]!),
              double.parse(e[21]!),
            ))
        .toList();

    // The cap's soffit: the horizontal line at the foot of the section.
    final soffit = lines
        .where((l) =>
            l.$2 == l.$4 && l.$1 > sectionX && l.$1 < sectionX + design.i.lengthMm)
        .map((l) => l.$2)
        .reduce((a, b) => a < b ? a : b);

    // The pile's two faces: vertical, of the pile's own width apart, running
    // down from the soffit.
    final faces = lines
        .where((l) =>
            l.$1 == l.$3 &&
            (l.$2 - soffit).abs() < 0.5 &&
            l.$4 < soffit - 1 &&
            l.$1 > sectionX)
        .toList();
    expect(faces, isNotEmpty, reason: 'the pile has two faces down from the soffit');

    final xs = faces.map((l) => l.$1.round()).toList()..sort();
    final pairs = <int, int>{};
    for (final x in xs) {
      final match = xs.where((o) => (o - x - 2 * r).abs() < 1).toList();
      if (match.isNotEmpty) pairs[x] = match.first;
    }
    expect(pairs, isNotEmpty,
        reason: 'the two faces are the pile\'s own diameter apart');
    expect(pairs.length, design.pileX.toSet().length,
        reason: 'one pile per position along the cut, not one per pile');

    // No line closes the pile at its foot: two faces that meet at a point are
    // a tapered pile, and a bored pile is cut square.
    final facesX = pairs.keys.toList();
    for (final l in lines) {
      if ((l.$2 - l.$4).abs() < 0.5) continue; // horizontal only
      final a = l.$1, b = l.$3;
      final onLeft = facesX.any((x) => (a - x).abs() < 1 || (b - x).abs() < 1);
      final onRight = facesX.any((x) => (a - x - 2 * r).abs() < 1 || (b - x - 2 * r).abs() < 1);
      expect(onLeft && onRight, isFalse,
          reason: 'a line joins the two faces of one pile: that is a taper');
    }

    // The break's ends land on the faces, not in the air under them: a zigzag
    // that floats is a scratch on the sheet, not a cut. Two millimetres on the
    // paper is the tolerance.
    final tol = 2.0 * 20; // 2 mm at the drawing's 1:20
    for (final entry in pairs.entries) {
      for (final face in [entry.key.toDouble(), entry.value.toDouble()]) {
        final touch = lines.where((l) {
          final ends = [(l.$1, l.$2), (l.$3, l.$4)];
          return ends.any((e) =>
              (e.$1 - face).abs() < tol &&
              e.$2 < soffit - 1 &&
              e.$2 > soffit - design.i.pileDiameterMm - 300);
        });
        expect(touch, isNotEmpty,
            reason: 'the break does not reach the pile\'s face at x=$face');
      }
    }

    // Nothing round hangs under the soffit: a half circle there is a pile a
    // reader has to be told is a pile.
    final under = entitiesOf(dxf, 'CIRCLE')
        .map((e) => (double.parse(e[10]!), double.parse(e[20]!)))
        .where((c) => c.$1 > sectionX - 1 && c.$2 < soffit - 1)
        .toList();
    expect(under, isEmpty, reason: 'nothing round hangs under the soffit');
    final arcsUnder = entitiesOf(dxf, 'ARC')
        .map((e) => (double.parse(e[10]!), double.parse(e[20]!)))
        .where((c) => c.$1 > sectionX - 1 && c.$2 < soffit + 1)
        .toList();
    expect(arcsUnder, isEmpty,
        reason: 'the pile is not drawn as an arc under the cap');
  });

  test('a bar mark points at its bar, from outside the plan', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime.now(),
    ).build(sheet: false).toDxf();

    final l = design.i.lengthMm.toDouble();
    final w = design.i.widthMm.toDouble();
    final cover = design.i.coverMm;
    final lines = entitiesOf(dxf, 'LINE')
        .map((e) => (double.parse(e[10]!), double.parse(e[20]!),
            double.parse(e[11]!), double.parse(e[21]!)))
        .where((e) => e.$1 <= l + 400 && e.$3 <= l + 400 && e.$2 <= w + 400)
        .toList();

    // A leader starts on a bar - the bar's own end, which is a cover inside the
    // plan - and runs out of it. Nothing on the dimension layer crosses the mat
    // to say where it points.
    final inside = lines.where((e) =>
        e.$1 > cover + 1 &&
        e.$3 > cover + 1 &&
        e.$1 < l - cover - 1 &&
        e.$3 < l - cover - 1 &&
        e.$2 > cover + 1 &&
        e.$4 > cover + 1 &&
        e.$2 < w - cover - 1 &&
        e.$4 < w - cover - 1 &&
        (e.$1 != e.$3 || e.$2 != e.$4));
    // The only lines wholly inside the plan are the bars themselves: a leader
    // is not one of them, so a leader-length line inside the mat is the defect.
    for (final e in inside) {
      final horizontal = (e.$2 - e.$4).abs() < 0.5;
      final vertical = (e.$1 - e.$3).abs() < 0.5;
      expect(horizontal || vertical, isTrue,
          reason: 'a line inside the plan is neither a bar nor a leader');
    }

    // B1 and B2 start on the steel: B1 on the last across bar's right end, B2
    // on the first along bar's top end.
    final b1 = lines.where((e) =>
        (e.$2 - e.$4).abs() < 0.5 &&
        (e.$1 - (l - cover)).abs() < 1 &&
        e.$3 > l);
    expect(b1, isNotEmpty, reason: 'B1 does not start on the bar it names');
    final b2 = lines.where((e) =>
        (e.$1 - e.$3).abs() < 0.5 &&
        (e.$2 - (w - cover)).abs() < 1 &&
        e.$4 > w);
    expect(b2, isNotEmpty, reason: 'B2 does not start on the bar it names');
  });

  test('the pile is drawn broken in the plan: it is under the mat', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime.now(),
    ).build(sheet: false).toDxf();

    final circles = entitiesOf(dxf, 'CIRCLE');
    expect(circles, isNotEmpty);
    for (final c in circles) {
      final x = double.parse(c[10]!);
      final y = double.parse(c[20]!);
      final isPile = design.pileX.any((p) => (p - x).abs() < 1) &&
          design.pileY.any((p) => (p - y).abs() < 1);
      if (!isPile) continue;
      expect(c[8], 'pile',
          reason: 'the pile is on its own layer, so it can print broken');
      expect(c[6], 'DASHED',
          reason: 'a solid circle over the mat says the pile is above it');
    }
  });

  test('the bottom mat sits inside the cover, not on the soffit', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime.now(),
    ).build(sheet: false).toDxf();

    final sectionX = design.i.lengthMm + 1400;
    final lines = entitiesOf(dxf, 'LINE')
        .map((e) => (
              double.parse(e[10]!),
              double.parse(e[20]!),
              double.parse(e[11]!),
              double.parse(e[21]!),
            ))
        .toList();
    final soffit = lines
        .where((l) =>
            l.$2 == l.$4 &&
            l.$1 > sectionX &&
            l.$1 < sectionX + design.i.lengthMm)
        .map((l) => l.$2)
        .reduce((a, b) => a < b ? a : b);

    // The bar's own centre is one radius above the cover, so its face is the
    // cover: a bar drawn on the soffit has no cover on the sheet whatever the
    // note says.
    final circles = entitiesOf(dxf, 'CIRCLE')
        .map((e) => (
              double.parse(e[10]!),
              double.parse(e[20]!),
              double.parse(e[40]!),
            ))
        .where((c) => c.$1 > sectionX && c.$2 > soffit)
        .toList();
    expect(circles, isNotEmpty, reason: 'the section shows its mat');
    final lowest = circles.map((c) => c.$2 - c.$3).reduce((a, b) => a < b ? a : b);
    expect(lowest - soffit, closeTo(design.i.coverMm, 1),
        reason: 'the bottom bar\'s face is the cover above the soffit');
  });

  test('a dimension line stands off the member it measures', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final dxf = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime.now(),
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

  // The register's S-03b is the kernel plate - the one the plates page writes -
  // and its paper and scale are that plate's own measurement. The DXF pile cap
  // drawing is a second stack with its own scale ladder, so it is measured
  // against what it draws, not against the register: two drawings of the same
  // cap at two scales is not a drift as long as each says its own scale and
  // each is right for what it prints.
  test("the register's S-03b is the scale the kernel plate composes at", () {
    final entry = PlateRegister.byNumber('S-03b')!;
    expect(entry.state, PlateState.built);
    // C1, the cap the register was measured on: 790 square, 450 thick, one
    // pile of 600 on a 450 column. The plate carries the cap's final size -
    // PileCapAtColumn.lengthMm, widthMm and thicknessMm - and the fractions
    // the cap was checked at.
    final plate = PileCapPlate(
      mark: 'C1',
      lengthMm: 790,
      widthMm: 790,
      thicknessMm: 450,
      coverMm: 75,
      pileDiameterMm: 600,
      pileFractions: const <(double, double)>[(0.5, 0.5)],
      columnBMm: 450,
      columnHMm: 450,
      barsX: 2,
      barsY: 2,
      bottomBarMm: 20,
    );
    final laid = const LayoutEngine().compose(
      views: plate.viewsAt(5),
      viewsAt: plate.viewsAt,
      paper: const Paper(size: PaperSize.a3),
      block: const TitleBlock(
        project: 'Building A',
        title: 'PILE CAP C1',
        sheetNo: 'S-03b',
      ),
    );
    expect(laid.sheets, isNotEmpty, reason: laid.refusals.join('; '));
    final sheet = laid.sheets.first;
    expect(sheet.paper.size.code, entry.measuredPaper);
    expect(sheet.block.scale, entry.measuredScale);
  });

  test('the pile cap DXF states the scale its own ladder picks', () {
    // Nine piles on the default size: the drawing is four times the cap the
    // register measures, so the DXF ladder takes 1:50 on A3, and it says so.
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,
        fcu: 30,
        fy: 400,
        maxAggregateMm: 20,
      ),
    )!;
    final view = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Building A',
      date: DateTime(2026, 12, 29),
      plotDenominator: 20,
    ).build(sheet: false);
    final chosen = SheetComposer(
      frame: SheetFrame(
        paper: SheetPaper.a3,
        title: 'PILE CAP DETAILS',
        number: 'S-03b',
        scale: 'as noted',
        project: 'Building A',
        date: DateTime(2026, 12, 29),
        level: 'GROUND',
        scheduleColumnMm: 0,
        notes: const <String>['all dimensions in millimetres'],
      ),
    ).scaleFor(view);
    expect(chosen, isNotNull);
    expect(chosen!.label, '1:50');
  });
}

/// The register's paper as the DXF frame wants it. The register holds the
/// paper as the words printed on the sheet - A1, A2, A3 - and this is the one
/// place the drawing stack turns them into its own enum.
SheetPaper _paperOf(String code) => switch (code.trim().toUpperCase()) {
      'A1' => SheetPaper.a1,
      'A2' => SheetPaper.a2,
      'A3' => SheetPaper.a3,
      'A4' => SheetPaper.a4,
      _ => throw StateError('the register names a paper this stack cannot plot: '
          '$code'),
    };
