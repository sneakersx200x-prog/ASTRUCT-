// The 50 mm spacing floor in `spacingFor` is the app's own, and it is only
// safe while every slab bar is small enough that 50 mm centres still leaves the
// clear space cl. 7-3-3-1 item ب asks for: b >= max(phi, 1.5 D), D the nominal
// maximum aggregate, 20 mm.
//
// A 25 mm bar added to `kSlabBars` would break that silently: the floor would
// keep setting 50 mm centres and leave 25 mm clear where the clause asks 30.
// This test is the alarm for that change, not a check on the engine.
//
//   flutter test test/slab_bar_diameter_guard_test.dart
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/tools/bar_spacing.dart';

/// The largest nominal aggregate the app's concrete is graded for.
const double _maxAggregateMm = 20;

/// The clear space cl. 7-3-3-1 item ب asks for, on a bar of [dia].
double _clearSpaceAsked(double dia) =>
    dia > 1.5 * _maxAggregateMm ? dia : 1.5 * _maxAggregateMm;

void main() {
  test('no slab bar is above the diameter the 50 mm floor covers', () {
    for (final double d in kSlabBars) {
      expect(
        d,
        lessThanOrEqualTo(2 * _maxAggregateMm),
        reason: 'kSlabBars carries a $d mm bar. `spacingFor` floors at 50 mm '
            'centres, and above ${2 * _maxAggregateMm} mm that floor is under '
            'the clear space the clause asks for. A bar that large needs its '
            'own clear-space check before it joins this list, otherwise the '
            'floor sets bars the clause forbids.',
      );
    }
  });

  test('the floor leaves the clear space the clause asks at every bar it sets',
      () {
    for (final double d in kSlabBars) {
      final double clear = kBarSpacingFloorMm - d;
      expect(
        clear,
        greaterThanOrEqualTo(_clearSpaceAsked(d)),
        reason: 'a $d mm bar at ${kBarSpacingFloorMm.toStringAsFixed(0)} mm '
            'centres leaves $clear mm clear, and the clause asks '
            '${_clearSpaceAsked(d)} mm at D = $_maxAggregateMm mm.',
      );
    }
  });
}
