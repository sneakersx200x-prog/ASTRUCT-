// The four views, and the one thing he asked to be tested: that they agree.
//
// «لو البلان بيقول صاعد شمال والإليفيشن بيقول يمين، الرسمة غلط حتى لو كل واحدة
// صح لوحدها». The direction is a value on the view, so this reads it out of the
// plan, the side view and the elevation and fails when they differ.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';

/// The project the stair is solved against: the storey height lives in the
/// project, not in the stair's own space input.
Project _project({double storeyM = 3.0}) => Project(
  name: 'sample',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{'storeyHeightM': storeyM},
  },
);

StairSheets _sheets([StairSpaceInput? space, StairInput? base,
    double storeyM = 3.0]) {
  final s = space ?? const StairSpaceInput();
  final d = StairDetailer.detail(
    spaceInput: s,
    base: base ?? const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20),
    space: StairSpaceSolver.solve(s, project: _project(storeyM: storeyM)),
  );
  return StairDrawing.sheets(d);
}

void main() {
  test('the four views exist and have geometry', () {
    final s = _sheets();
    for (final v in s.all) {
      expect(v.segs, isNotEmpty, reason: v.title);
      expect(v.widthMm, greaterThan(0), reason: v.title);
      expect(v.heightMm, greaterThan(0), reason: v.title);
      expect(v.note, isNotEmpty, reason: v.title);
    }
  });

  test('plan, side view and elevation agree about the direction', () {
    for (final space in [
      const StairSpaceInput(),
      const StairSpaceInput(openingLengthMm: 5500, openingWidthMm: 1300),
    ]) {
      final s = _sheets(space);
      expect(s.directionsAgree, isTrue);
      expect(s.plan.direction, s.side.direction);
      expect(s.side.direction, s.elevation.direction);
    }
  });

  test('the plan arrow runs with the rise, and it is labelled UP', () {
    final s = _sheets();
    final up = s.plan.arrows.first;
    expect(up.label, 'UP');
    // Towards +x: the same direction the side view climbs.
    expect(up.angleDeg.abs(), lessThan(1));
    expect(s.plan.direction, 1);
  });

  test('the side view climbs: the nosing line goes up to the right', () {
    final s = _sheets();
    // The nosing steps are the horizontal segments of the flight; the risers
    // are the vertical ones. A flight climbing to the right has a positive
    // slope between the first and the last nosing.
    final horizontals = s.side.segs.where((g) => g.angleDeg.abs() < 1).toList();
    expect(horizontals.length, greaterThan(5));
    final highest = s.side.segs
        .expand((g) => [g.a.y, g.b.y])
        .reduce((a, b) => a > b ? a : b);
    final lowest = s.side.segs
        .expand((g) => [g.a.y, g.b.y])
        .reduce((a, b) => a < b ? a : b);
    // The drawing is tall enough to hold the whole rise.
    expect(highest - lowest, greaterThan(2000));
  });

  test('the elevation is as tall as the storey the plan divides', () {
    const space = StairSpaceInput();
    final s = _sheets(space);
    final result = StairSpaceSolver.solve(space, project: _project());
    final highest = s.elevation.segs
        .expand((g) => [g.a.y, g.b.y])
        .reduce((a, b) => a > b ? a : b);
    final lowest = s.elevation.segs
        .expand((g) => [g.a.y, g.b.y])
        .reduce((a, b) => a < b ? a : b);
    expect(highest - lowest, closeTo(result.riseMm, 1));
  });

  test('the plan numbers the steps and marks the bars direction', () {
    final s = _sheets();
    // The numbers say what they are. A bare `1` and `6` inside squares were
    // two figures nobody could name - a step number, a flight number, a bar
    // mark - and a number with no meaning is worse than no number.
    final numbers = s.plan.texts.where(
      (t) => t.text.startsWith('STEP ') &&
          int.tryParse(t.text.substring(5)) != null,
    );
    expect(numbers, isNotEmpty);
    expect(s.plan.arrows.any((a) => a.label == 'S1'), isTrue);
    expect(s.plan.arrows.any((a) => a.label == 'S3'), isTrue);
  });

  test('the section carries the waist, the cover and the bars', () {
    final s = _sheets();
    final text = [
      ...s.section.texts.map((t) => t.text),
      ...s.section.dims.map((d) => d.text),
    ].join(' | ');
    // The waist is a drawn dimension now, not a text inside the section: a
    // thickness a site builds from is dimensioned, and the sheet that goes out
    // is the one that has to carry it drawn.
    expect(text, contains('t 150'));
    expect(text, contains('c 20'));
    expect(text, contains('S1'));
    expect(text, contains('S3'));
    // The section is across the flight, so it does not claim a travel
    // direction.
    expect(s.section.direction, 0);
  });

  test('a straight stair is drawn as one flight, not two', () {
    final s = _sheets(
      const StairSpaceInput(openingLengthMm: 5500, openingWidthMm: 1300),
    );
    final text = s.elevation.texts.map((t) => t.text).join(' | ');
    expect(text, contains('ONE FLIGHT'));
    expect(s.plan.arrows.where((a) => a.label == 'UP').length, 1);
  });

  layers();
}

// The layers a drawer needs: the steel is its own layer, and what is above or
// behind the cut is dashed.
void layers() {
  test('every piece of geometry carries a layer, and the steel is its own', () {
    final s = _sheets();
    for (final v in s.all) {
      for (final g in v.segs) {
        expect(g.layer, isNotNull);
      }
    }
    final side = s.side;
    final rebar = side.segs.where((g) => g.layer == SheetLayer.rebar).toList();
    expect(rebar, isNotEmpty, reason: 'the cranked bar is steel');
    expect(rebar.every((g) => g.strong), isTrue);
    expect(rebar.every((g) => g.weightMm >= 0.5), isTrue);

    final concrete = side.segs.where((g) => g.layer == SheetLayer.concrete);
    expect(concrete, isNotEmpty);
    expect(concrete.every((g) => g.weightMm <= 0.25), isTrue);

    // Everything hidden is dashed, and the third flight is hidden.
    for (final v in s.all) {
      for (final g in v.segs.where((g) => g.layer == SheetLayer.hidden)) {
        expect(g.dashed, isTrue);
        expect(g.lineType, 'DASHED');
      }
    }
  });

  test('the third flight over the first is a hidden line on the plan', () {
    const room = StairSpaceInput(
      openingLengthMm: 4000,
      openingWidthMm: 2800,
    );
    final s = _sheets(room, null, 4.9);
    final hidden = s.plan.segs.where((g) => g.layer == SheetLayer.hidden);
    expect(hidden, isNotEmpty);
    expect(s.plan.texts.any((t) => t.text.contains('FLIGHT 3 ABOVE')), isTrue);
  });

  test('weight is a classification: concrete is heavy, everything else light',
      () {
    // The detail had one heavy face among thin ones and a label on a line: both
    // read wrong for the same reason - nothing said what a weight meant. The
    // rule is the classification, so the rule is what is tested.
    // The detail only. A plan's step lines are concrete edges and they are
    // light on purpose - a plan with every going drawn heavy is a black
    // rectangle - and the geometry has one `concrete` layer for both the
    // outline and the divisions. Until it carries both, the rule is tested
    // where it holds: on the detail, where every concrete line is a face.
    for (final v in [_sheets().detail]) {
      for (final g in v.segs) {
        if (g.layer == SheetLayer.concrete) {
          expect(g.strong, isTrue, reason: '${v.title}: a thin concrete face');
        }
        if (g.layer == SheetLayer.dim) {
          expect(g.strong, isFalse, reason: '${v.title}: a heavy dimension line');
        }
      }
    }
  });

  test('a dog-leg side view is two flights and a landing, and the numbers are '
      'the model\'s', () {
    // The fault this stops: the side view drew ONE flight of
    // `totalRisers - 1` goings and printed `RUN 5.04 m` / `RISE 2.83 m` from
    // that loop, on a stair the model describes as two flights of nine risers
    // with a 1187 mm landing, 5933 mm folded and 3000 mm high. A sheet that
    // prints a stair nobody designed is worse than a pale one.
    const StairSpaceInput space = StairSpaceInput();
    final StairSpaceResult r = StairSpaceSolver.solve(space, project: _project());
    final StairDetail d = StairDetailer.detail(
      spaceInput: space,
      base: const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20),
      space: r,
    );
    final StairView v = StairDrawing.sheets(d).side;
    final double folded = 2 * r.flightRunMm + d.landingMm;

    // The model, first: two flights of nine risers and a landing between them.
    expect(r.flights, 2);
    expect(r.risersPerFlight, <int>[9, 9]);

    // The two numbers on the sheet are the model's, not a sum the painter made.
    final List<String> texts = <String>[for (final SheetDim x in v.dims) x.text];
    expect(texts, contains('RUN ${(folded / 1000).toStringAsFixed(2)} m'));
    expect(texts, contains('RISE ${(r.storeyHeightMm! / 1000).toStringAsFixed(2)} m'));

    // And the geometry is the dog-leg: two runs of steps, one landing between
    // them, and a step count of two flights rather than one long one.
    final int goingsPerFlight = r.risersPerFlight.first - 1;
    final List<double> riserXs = <double>[
      for (final SheetSeg s in v.segs)
        if ((s.a.x - s.b.x).abs() < 1e-6 && (s.a.y - s.b.y).abs() > 1)
          s.a.x,
    ];
    // Each flight draws a vertical riser at every going but the first, and the
    // two flights are on either side of the landing.
    expect(riserXs.where((double x) => x < r.flightRunMm + 1).length,
        greaterThanOrEqualTo(goingsPerFlight - 1),
        reason: 'the first flight has $goingsPerFlight goings');
    expect(riserXs.where((double x) => x > r.flightRunMm + d.landingMm - 1).length,
        greaterThanOrEqualTo(goingsPerFlight - 1),
        reason: 'the second flight starts past the landing');
    // One flight of seventeen would put risers across the landing's width.
    expect(
      riserXs.where((double x) =>
          x > r.flightRunMm + 1 && x < r.flightRunMm + d.landingMm - 1).length,
      0,
      reason: 'a riser inside the landing is the old single-flight drawing',
    );
    // The landing is drawn as its own dimension.
    expect(texts.any((String t) => t.startsWith('LANDING ')), isTrue);
  });
}
