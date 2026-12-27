// The connection line prints the numbers it compared.
//
// The screen showed `t_c = 1238 >= 0.8 t_b = 1238` beside a beam of 1548 mm and
// a column of 1238.4 mm. The condition held - the column is 0.8 of the beam by
// construction - but 0.8 x 1548 is 1238.4, so a reader who multiplies finds the
// printed pair false. The comparison was right and the sentence was wrong, and
// a sentence that reads false teaches the reader to stop checking.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/influence/frame_system.dart';

void main() {
  test('a derived column depth prints the value the condition used', () {
    const tb = 1548.0;
    const tc = tb * 0.8; // 1238.4
    final j = jointType(beamDepthM: tb / 1000, columnDepthM: tc / 1000);
    expect(j.rigid, isTrue);
    expect(j.verdict, contains('1238.4'));
    // And the reader's own arithmetic now closes: 0.8 x 1548 is the number
    // printed on both sides of the sign.
    expect(j.verdict, contains('0.8 t_b = 1238.4'));
  });

  test('a whole millimetre still prints without a decimal', () {
    final j = jointType(beamDepthM: 1.2, columnDepthM: 1.2);
    expect(j.verdict, contains('t_c = 1200'));
    expect(j.verdict, isNot(contains('1200.0')));
  });

  test('the between-the-two states print their own numbers', () {
    // 1400 column against a 1548 beam: below 0.8 t_b = 1238.4? No - above it,
    // so this one is rigid. Take 1250 instead: above 1238.4, still rigid.
    // The middle state needs tc between tb/2 and 0.8 tb: 1000 < tc < 1238.4.
    final j = jointType(beamDepthM: 1.548, columnDepthM: 1.1);
    expect(j.rigid, isFalse);
    expect(j.verdict, contains('1100'));
    expect(j.options, isNotEmpty);
  });
}
