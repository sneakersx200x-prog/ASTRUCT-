// Every shape either has a closed form or says why it has none.
//
// The kernel's own check reads the reference file; this one holds the other
// half of the same promise: a shape with no closed form is not a shape that
// shows nothing. It shows a line that names the reason, and this test is what
// stops the two from drifting apart - a new shape added without deciding which
// it is fails here, by name.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/closed_form.dart';
import 'package:astruct/engine/design/analysis/line_shapes.dart';

void main() {
  test('the shapes with no closed form are named, and the reason is not empty',
      () {
    final Set<LineShapeKind> refused = <LineShapeKind>{};
    for (final LineShapeKind kind in LineShapeKind.values) {
      final String? reason = closedFormRefusal(kind);
      if (reason == null) continue;
      expect(reason.trim(), isNotEmpty,
          reason: '$kind is refused with an empty reason');
      expect(reason.toLowerCase(), contains('no closed form'),
          reason: '$kind must say what it is missing, not only that it is missing');
      refused.add(kind);
    }
    expect(
      refused,
      <LineShapeKind>{LineShapeKind.overhang, LineShapeKind.truss},
      reason: 'the shapes this engine cannot check against a formula. A new '
          'shape belongs in this set or has a closed form written for it - the '
          'one thing it may not do is fall through in silence.',
    );
  });

}
