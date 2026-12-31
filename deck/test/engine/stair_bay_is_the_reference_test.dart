// A stair is on the drawing because the plan marks its bay.
//
// The module alone is inputs, not an element - the same rule the walls taught:
// a wall module with no wall in the model is a set of numbers, not a wall. The
// stair used to be detailed from the module's own 3.60 m opening when no bay
// was marked, so a building with no stair in its plan carried 682.70 kg of
// stair steel in its bill and printed a crack width of 0.000 mm.
//
// These run on the reference building, not on a fixture: a real model with a
// real grid, once with a bay marked and once without.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/stair_quantities.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/state/app_state.dart';

Project _project() {
  final Project p = referenceProject();
  // The stair is detailed to the slab cover, and the project holds it.
  p.setValue('cover', 'slab', 25.0);
  return p;
}

void main() {
  test('a building with no bay in its plan has no stair, and says so', () {
    final Project p = _project();
    final BuildingModel model = referenceBuilding(p);
    expect(model.stairBayM, isNull, reason: 'the fixture marks no bay');
    final StairSteel steel = stairSteelFor(model, fy: 420);
    expect(steel.kg, isNull,
        reason: 'a stair the plan does not hold is not in the bill');
    expect(steel.missing, contains('no stair bay is marked'));
    // The app's own model is a different model: it marks the bay the project
    // holds (0,0)-(5,6), so the app has a stair while this fixture does not.
    // The bill follows the model it is given, which is the whole point of the
    // fix - and it is why the two must not be compared as if they were one.
    final AppState app = AppState(webFonts: false)..openProject(p);
    expect(app.model?.stairBayM, isNotNull,
        reason: 'the app builds its own model, and that model marks a bay');
  });

  test('a building whose plan marks a bay has the stair, at that bay', () {
    final Project p = _project();
    final BuildingModel model = referenceBuilding(p, stairBay: (1, 1));
    final StairSpaceInput? room = stairSpaceInputFor(model);
    expect(room, isNotNull, reason: 'the bay is marked, so there is a room');
    final StairSteel steel = stairSteelFor(model, fy: 420);
    expect(steel.missing, isNull);
    expect(steel.kg, isNotNull);
    expect(steel.kg!, greaterThan(0));
    expect(steel.runs, greaterThan(0));
    final AppState app = AppState(webFonts: false)..openProject(p);
    final reading = app.reading()!;
    expect(reading.stairDetail, isNotNull);
    expect(reading.stairCrack?.width?.wkMm, isNotNull,
        reason: 'a stair that exists has a crack width, measured');
    // And the room is the bay's own opening, not the module's default.
    expect(
      room!.openingLengthMm,
      anyOf(greaterThan(3600), lessThan(3600)),
      reason: 'the opening comes from the bay the plan marks',
    );
  });
}
