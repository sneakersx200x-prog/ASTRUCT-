// The stair reaches the bill, or says why it does not.
//
// The quantity board counts a stair only when it is handed one, and nothing in
// the app handed it one: the member was in the model and absent from the bill,
// and the total looked like a total. These tests hold both halves of the link:
// a stated stair comes back with quantities, an unstated one comes back with a
// reason and not a zero.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_board_link.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';

/// The project a bill is counted against. It types a slab cover, because the
/// stair is detailed to the cover and there is no default: a project without
/// one is a refusal of its own, and that is its own test below.
Project mk(Map<String, dynamic>? stair, {bool cover = true}) =>
    Project(name: 'test', modules: {
      'model': {'storeyHeightM': 3.06},
      if (cover) 'cover': {'slab': 20},
      if (stair != null) 'stair': stair,
    });

void main() {
  test('a stair the project does not state is refused with its reason', () {
    final r = stairTakeoffForProject(project: mk(null), fcu: 30, fy: 420);
    expect(r.takeoff, isNull);
    expect(r.missing, isNotNull);
    // The reason names what the project has to state, not "unknown error".
    // It used to name the landing support, because a stair was detailed on the
    // module's default opening and only the landing was missing. With no bay
    // marked there is no stair, and the reason says that.
    expect(r.missing, contains('no stair is on the plan'));
  });

  test('a project with no slab cover refuses the stair and names the cover', () {
    final r = stairTakeoffForProject(
      project: mk(<String, dynamic>{'landingSupport': 'beam'}, cover: false),
      // The room the stair has: the bay the plan marks. The module alone is
      // inputs, not an element, and the app no longer details a default opening.
      spaceInput: StairSpaceInput(),
      fcu: 30,
      fy: 420,
    );
    expect(r.takeoff, isNull);
    // Not "unknown error", and not a stair counted on the app's own default.
    expect(r.missing, contains('slab cover'));
    expect(r.missing, contains('4-13'));
  });

  test('a stated stair comes back with quantities and marks', () {
    final r = stairTakeoffForProject(
      project: mk(<String, dynamic>{'landingSupport': 'beam'}),
      // The room the stair has: the bay the plan marks. The module alone is
      // inputs, not an element, and the app no longer details a default opening.
      spaceInput: StairSpaceInput(),
      fcu: 30,
      fy: 420,
    );
    final t = r.takeoff;
    expect(r.missing, isNull);
    expect(t, isNotNull);
    expect(t!.marks, 7);
    expect(t.concreteM3, greaterThan(0));
    expect(t.steelKg, greaterThan(0));
    expect(t.formworkM2, greaterThan(0));
  });

  test('the concrete is the sum of its parts, not a second number', () {
    final t = stairTakeoffForProject(
      project: mk(<String, dynamic>{'landingSupport': 'beam'}),
      // The room the stair has: the bay the plan marks. The module alone is
      // inputs, not an element, and the app no longer details a default opening.
      spaceInput: StairSpaceInput(),
      fcu: 30,
      fy: 420,
    ).takeoff!;
    final sum = t.concreteParts.fold<double>(0, (a, p) => a + p.m3);
    expect(t.concreteM3 - sum, closeTo(0, 1e-9));
  });
}
