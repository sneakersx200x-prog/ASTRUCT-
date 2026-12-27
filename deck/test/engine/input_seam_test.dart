// An input that was never handed in refuses; it does not compute.
//
// The engines take their inputs as a parameter so that nothing reaches for a
// static. The cost of a parameter is that a call site can forget it, and the
// default is what a forgotten one gets. That default has to be a refusal: a
// beam designed on the demo's 250 mm width and no grades is a number that looks
// like an answer, and a number that looks like an answer is worse than a hole.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project_inputs.dart';

void main() {
  test('an input nobody handed in carries no values and names what it lacks', () {
    const none = ProjectInputs.empty();
    expect(none.supplied, isFalse, reason: 'the seam has to know it is empty');

    final covers = coverReadiness(none);
    expect(covers.complete, isFalse,
        reason: 'a cover nobody entered is not a cover');
    expect(covers.unset, isNotEmpty,
        reason: 'the values are refused by name, not silently defaulted');
    expect(covers.demo, isFalse,
        reason: 'an empty input is not the demo building, which is a real set '
            'of values with a reason to be there');

    final materials = materialsReadiness(none);
    expect(materials.fcu, isNull);
    expect(materials.fy, isNull);
    expect(materials.complete, isFalse);
    expect(materials.unset, containsAll(<String>['f_cu', 'f_y']));
  });
}
