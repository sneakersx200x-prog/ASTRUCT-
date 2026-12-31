// The stair's takeoff, for the bill of quantities.
//
// The board counts a stair only when it is handed one, and until this file
// existed nothing in the app handed it one: the stair was in the model, the
// quantity board had a `stair` parameter, and the two never met. The member was
// simply absent from the bill, and the total looked like a total.
//
// Everything here is read from the live stair engine - the detail from
// [stairDetailForSchedule], the geometry from the space the engine solved - so
// the bill counts the stair the drawings and the schedule describe, not a
// second stair built from the same numbers by hand.
//
// A stair the engine refuses comes back as no takeoff with the refusal in
// words. Null is not zero: a member that was refused is a member that was not
// counted, and a caller that prints a zero for it prints a bill that says the
// stair weighs nothing.
library;

import '../../input/project/project.dart';
import '../schedule/bar_schedules.dart';
import './stair_space.dart' show StairSpaceInput;
import './stair_takeoff.dart';

/// The stair's quantities for this project, or the reason there are none.
///
/// [fcu] and [fy] are the grades the rest of the set is designed on: the caller
/// hands them in rather than letting this function choose, so one bill cannot
/// count two concretes.
({StairTakeoff? takeoff, String? missing}) stairTakeoffForProject({
  required Project project,
  required double fcu,
  required double fy,
  /// The room the stair has, handed down to the detail: the bill, the drawing
  /// and the plate count and draw one stair only if they are given one room.
  StairSpaceInput? spaceInput,
}) {
  // The reason the stair is not counted, said here rather than left to the
  // null: a total that drops 682 kg between two runs has to say why, or the
  // reader concludes the steel was lost.
  if (spaceInput == null) {
    return (
      takeoff: null,
      missing: 'no stair is on the plan: the bay a stair stands in is marked on '
          'the plan page, and the stair is detailed inside it',
    );
  }
  final detail = stairDetailForSchedule(
    project: project,
    fcu: fcu,
    fy: fy,
    spaceInput: spaceInput,
  );
  // No cover typed, no stair: the detail comes back null rather than detailed
  // on the app's default, and the bill says which input is missing.
  if (detail == null) {
    return (
      takeoff: null,
      missing: 'the project has not typed a slab cover, and the stair is '
          'detailed to it: Table 4-13 raises a typed number, it does not '
          'replace one nobody entered',
    );
  }
  if (detail.refused) {
    return (
      takeoff: null,
      missing: detail.refusal ??
          'the stair is refused and the detail gives no reason',
    );
  }
  final space = detail.space;
  if (!space.fits) {
    return (
      takeoff: null,
      missing: 'the stair does not fit the opening it is given: '
          'it needs ${space.requiredLengthMm.toStringAsFixed(0)} x '
          '${space.requiredWidthMm.toStringAsFixed(0)} mm and the opening is '
          '${space.openingLengthMm.toStringAsFixed(0)} x '
          '${space.openingWidthMm.toStringAsFixed(0)} mm',
    );
  }
  // The goings are one fewer than the risers in a flight: the last riser lands
  // on the floor, and the going under it belongs to the next flight.
  final goings = space.risersPerFlight.isEmpty
      ? 0
      : space.risersPerFlight.first - 1;
  if (goings <= 0) {
    return (
      takeoff: null,
      missing: 'the flight has no goings to count: '
          '${space.risersPerFlight.isEmpty ? 0 : space.risersPerFlight.first} '
          'risers in a flight',
    );
  }
  return (
    takeoff: stairTakeoff(
      detail: detail,
      runMm: space.flightRunMm,
      slopeDeg: space.slopeDeg,
      widthMm: space.widthMm,
      waistMm: detail.designThicknessMm,
      riserMm: space.riserMm,
      treadMm: space.treadMm,
      goingsPerFlight: goings,
      landingMm: space.midLandingMm,
      overallWidthMm: 2 * space.widthMm + space.flightGapMm,
    ),
    missing: null,
  );
}
