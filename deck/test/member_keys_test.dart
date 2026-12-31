import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/member_keys.dart';

/// The names the plan, the 3D view, the stored design and the report all use.
/// They were built in five places once and the beam's two halves were swapped
/// in one of them; these are the shapes, written down so a change is a failure
/// and not a discovery on his phone.
void main() {
  test('a column is named by its crossing', () {
    expect(columnKeyOf(0, 0), 'col:0,0');
    expect(columnKeyOf(2, 1), 'col:2,1');
  });

  test('a beam is named by the line it sits on, then its span', () {
    // beam:x:2,1 is the beam on y line 2 (drawn at x line 2), second span.
    expect(beamKeyOf('x', 2, 1), 'beam:x:2,1');
    expect(beamKeyOf('y', 0, 3), 'beam:y:0,3');
  });

  test('a column key is not a beam key', () {
    expect(columnKeyOf(1, 2) == beamKeyOf('x', 1, 2), isFalse);
  });
}
