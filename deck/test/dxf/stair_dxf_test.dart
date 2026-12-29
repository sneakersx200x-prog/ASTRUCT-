import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart' as dxf;
import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/engine/design/stair/stair_bars.dart';
import 'package:astruct/engine/input/tools/bar_spacing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';

import 'dxf_guard.dart';

// The stair sheet: the flight drawn from the engine's own numbers, the bars as
// the engine's calls, and the same rounded values the stair screen prints.
void main() {
  final input = const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20);
  final design = StairEngine.run(input);
  final doc = StairDxf(
    input: input,
    design: design,
    projectName: 'Test project',
    date: DateTime(2026, 12, 23),
  ).build();
  final text = doc.toDxf();

  test('the sheet prints the numbers the stair screen prints', () {
    // The screen formats these with the same expressions; a sheet that rounds
    // differently would be a second design on paper.
    expect(text, contains(design.thetaDeg.toStringAsFixed(2)));
    expect(text, contains(design.clearSpanM.toStringAsFixed(3)));
    expect(text, contains(design.spanM.toStringAsFixed(3)));
    expect(text, contains(design.factoredKnm2.toStringAsFixed(3)));
    expect(text, contains(design.momentKnmPerM.toStringAsFixed(3)));
    // The equation that produced wu is on the sheet beside it: a design load
    // with no combination named is a number nobody can check.
    expect(text, contains(design.governingCombination));
    expect(text, contains(design.governingEquation));
    expect(design.governingCombination, '3-2',
        reason: 'this flight\'s live load is under 75 % of its dead');
    for (final v in [
      design.minThicknessMm,
      design.effectiveDepthMm,
      design.asRequired,
      design.asMinPerMetreMm2,
      design.asProvided,
      design.spacingMm,
      design.distribution,
      design.bottomAtSupports,
    ]) {
      expect(text, contains(v.toStringAsFixed(0)), reason: '$v mm');
    }
  });

  test('the main call is the engine spacing, not one this file chose', () {
    final main = StairBars.main(input, design);
    expect(main.diaMm, input.barMm);
    expect(main.spacingMm, design.spacingMm);
    expect(text, contains(main.call));
  });

  test('a deep waist gets a top mesh and a shallow one does not', () {
    const shallow = StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20, thicknessMm: 150);
    final shallowDoc = StairDxf(
      input: shallow,
      design: StairEngine.run(shallow),
      projectName: 'Test project',
    ).build().toDxf();
    expect(shallowDoc, contains('TOP MESH: none'));

    const deep = StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20, thicknessMm: 180);
    final deepDesign = StairEngine.run(deep);
    expect(deepDesign.topMesh, greaterThan(0));
    final deepDoc = StairDxf(
      input: deep,
      design: deepDesign,
      projectName: 'Test project',
    ).build().toDxf();
    expect(deepDoc, contains('TOP MESH: phi 8 @'));
  });

  test('every bar call on the sheet carries the area it was made for', () {
    // The bracket beside a call is read as what the call provides, so the call
    // has to provide at least the design's area - and the sheet has to print
    // the provided number, not the required one.
    final calls = <StairBarCall>[
      StairBars.main(input, design),
      StairBars.distribution(input, design),
      if (StairBars.topMesh(input, design) case final c?) c,
      if (StairBars.overSupports(input, design) case final c?) c,
    ];
    for (final c in calls) {
      expect(
        c.satisfiesDesign,
        isTrue,
        reason:
            '${c.what}: ${c.call} provides '
            '${c.providedMm2.toStringAsFixed(1)} for '
            '${c.fromAreaMm2.toStringAsFixed(1)} mm2/m',
      );
      expect(
        text,
        contains(c.providedMm2.toStringAsFixed(0)),
        reason: '${c.what} prints the area it provides',
      );
    }
  });

  test('a spacing rounded up would have been short, and is not used', () {
    // phi 8 at 125 provides 402 for a design asking 452; the call must be the
    // tighter one.
    final dist = StairBars.distribution(input, design);
    expect(dist.spacingMm, 100);
    expect(dist.providedMm2, greaterThanOrEqualTo(dist.fromAreaMm2));
    expect(spacingFor(452, 8, capMm: 300, grid: BarGrid.setout25), 100);
    expect(spacingFor(0, 8, capMm: 300, grid: BarGrid.setout25), 300);
  });



  test('the drawing measures itself with its labels in, not its lines only', () {
    // The lines are not the drawing: the numbers sit left of the flight and the
    // titles sit above it, and a reader that measures the geometry alone cuts
    // them off. This is the test that found the rise dimension outside the
    // drawing, so it stays: every text box has to fall inside what the geometry
    // measures, and the geometry is measured the way a consumer measures it.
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

  test('the stair sheet passes the guard', () {
    final problems = sheetProblems(text, name: 'stair');
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('the stair sheet is a whole file, written for the eye', () {
    expect(text, contains('AC1021'));
    expect(text, contains('EOF'));
    final dir = Directory('/tmp/astruct-dxf');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/stair.dxf').writeAsStringSync(text);
  });

  test('the notes stand clear of the sections, not on them', () {
    // The notes used to hang under the whole drawing and the block was moved to
    // the section's own column: on the first plate it came out the notes ran
    // through SECTION B-B, because a block that starts at the flight's right
    // edge is 3900 wide and the section begins 1700 further on. Measured here
    // rather than eyeballed: the lowest line of the drawing that is not a note,
    // against the top of the notes.
    final d = StairDxf(
      input: input,
      design: design,
      projectName: 'Building A',
    ).build(sheet: false);

    final notes = d.entities
        .whereType<dxf.DxfText>()
        .where((t) => t.at.y < -1000)
        .toList();
    expect(notes, isNotEmpty, reason: 'the notes are drawn');
    final notesTop = notes
        .map((t) => t.at.y + t.heightMm)
        .reduce((a, b) => a > b ? a : b);

    var lowest = double.infinity;
    void take(double y) {
      if (y < lowest) lowest = y;
    }

    for (final e in d.entities) {
      switch (e) {
        case dxf.DxfLine(:final a, :final b):
          if (a.y > -1000) take(a.y);
          if (b.y > -1000) take(b.y);
        case dxf.DxfPolyline(:final points):
          for (final p in points) {
            if (p.y > -1000) take(p.y);
          }
        case dxf.DxfCircle(:final centre, :final radiusMm):
          if (centre.y - radiusMm > -1000) take(centre.y - radiusMm);
        case dxf.DxfText(:final at):
          if (at.y > -1000) take(at.y);
        case _:
          break;
      }
    }

    expect(lowest.isFinite, isTrue);
    expect(
      lowest - notesTop,
      greaterThan(200),
      reason: 'the notes top out at ${notesTop.toStringAsFixed(0)} and the '
          'drawing above them comes down to ${lowest.toStringAsFixed(0)}: they '
          'have to stand clear of each other, not touch',
    );
  });
}
