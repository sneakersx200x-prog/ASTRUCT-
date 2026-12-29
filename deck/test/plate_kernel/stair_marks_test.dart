import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final Project project =
      Project(name: 'ST1', modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{'storeyHeightM': 3.2},
  });
  const StairSpaceInput spaceInput = StairSpaceInput(
    openingLengthMm: 3900,
    openingWidthMm: 2600,
    unitsPerFloor: 2,
    stairWidthMm: 1100,
    waistMm: 100,
    finishesMm: 30,
    landingThicknessMm: 100,
  );
  final StairSpaceResult space =
      StairSpaceSolver.solve(spaceInput, project: project);
  final StairInput input = StairInput(
    goingMm: space.treadMm,
    riserMm: space.riserMm,
    goingsPerFlight: space.risersPerFlight.first - 1,
    flightWidthM: space.widthMm / 1000,
    centrelineMm: space.flightRunMm,
    thicknessMm: 100,
    fcu: 30,
    fy: 420,
    coverMm: 25,
    barMm: 12,
    bearingMm: 200,
    supportWidthMm: 350,
    landingBeam: true,
    restraint: StairRestraint.simplySupported,
    loading: StairLoading.static,
    finishesKnm2: 1.5,
    liveKnm2: 3.0,
  );
  final StairDetail detail =
      StairDetailer.detail(spaceInput: spaceInput, base: input, space: space);
  final List<PlateView> views = StairPlate(
    mark: 'ST1',
    input: input,
    detail: detail,
    space: space,
    projectName: 'ST1',
  ).views();

  test('the stair details once the landing support is stated', () {
    expect(detail.refused, isFalse, reason: detail.refusal);
    expect(detail.flights, isNotEmpty);
  });

  // A schedule row nobody can find on a drawing is a row the fixer skips, and
  // a mark on a drawing with no row is steel nobody can cut. The two lists are
  // one list read from two ends.
  test('every mark in the schedule is on a view, and every mark on a view is '
      'in the schedule', () {
    final Set<String> drawn = <String>{
      for (final PlateView v in views)
        for (final Ent e in v.view.entities)
          if (e is BarMarkE) e.barTag,
    };
    final Set<String> scheduled = <String>{
      for (final StairBarMark m in detail.marks) m.mark,
    };
    expect(scheduled.difference(drawn), isEmpty,
        reason: 'these marks are in the schedule and on no drawing');
    expect(drawn.difference(scheduled), isEmpty,
        reason: 'these marks are on a drawing and in no schedule');
  });

  // The cross section states the bars: drawn at their true radius a 12 mm bar
  // is 0.6 mm at 1:20, and a section of dots that small reads as hatch.
  test('the cross section draws its bars at a size a reader can see', () {
    final PlateView cross =
        views.firstWhere((PlateView v) => v.label.contains('(CROSS)'));
    final Iterable<CircleE> bars = cross.view.entities.whereType<CircleE>();
    expect(bars, isNotEmpty, reason: 'the section carries the main bars');
    for (final CircleE b in bars) {
      expect(b.radiusMm / cross.scaleDenominator, greaterThanOrEqualTo(0.6),
          reason: 'a bar drawn under 0.6 mm on paper is a speck');
    }
    final String words = cross.view.entities
        .whereType<Txt>()
        .map((Txt t) => t.text)
        .join(' ');
    expect(words, contains('COVER 25'));
  });
}
