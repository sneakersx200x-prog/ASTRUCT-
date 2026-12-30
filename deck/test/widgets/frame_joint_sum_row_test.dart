// The sum row under a joint: a rigid joint closes on its members, a support
// closes with its reaction.
//
// The row used to flag every sum that was not zero, and the base of every
// column is one of those: the members there carry the moment into the
// foundation and can never add up to nothing. A flag that fires on a correct
// frame is worse than no flag, because the reader learns to skip it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/widgets/frame_joint_table.dart';

void main() {
  test('a support is not flagged for the moment its reaction carries', () {
    final ({String text, bool flagged}) base =
        FrameJointTable.sumRow(30.0535, true);
    expect(base.flagged, isFalse,
        reason: 'the base of a column sums to its reaction, not to zero');
    expect(base.text, '30.05  + R');
  });

  test('a rigid joint that does not close is still flagged', () {
    final ({String text, bool flagged}) joint =
        FrameJointTable.sumRow(12.5, false);
    expect(joint.flagged, isTrue,
        reason: 'two members meeting with nothing between them must add to 0');
    expect(joint.text, '12.50  !');
  });

  test('a joint that closes is quiet either way', () {
    expect(FrameJointTable.sumRow(0.0, false).flagged, isFalse);
    expect(FrameJointTable.sumRow(0.0, true).text, '0.00');
  });
}
