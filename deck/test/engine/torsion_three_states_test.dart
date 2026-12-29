// A torque nobody entered and a torque stated as zero are two different facts,
// and the beam used to treat both as nothing at all.
//
// `torsionReviewLine` began `if (torsionKnm <= 0 || torsion?.steel != null)
// return null;` - so at 0 and at null alike there was no row. A beam carrying a
// cantilever's torsion read exactly like a beam without any, and the design
// said nothing either way.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/beam/beam_engine.dart';

void main() {
  test('a torque not entered says so, and does not say zero', () {
    final line = torsionStateLine(torsionKnm: null);
    expect(line, contains('NOT ENTERED'));
    expect(line, contains('no torque is entered'));
    expect(line, isNot(contains('0.0 kNm')));
  });

  test('a stated zero says it is his statement, not an absence', () {
    final line = torsionStateLine(torsionKnm: 0);
    expect(line, contains('STATED'));
    expect(line, contains('0.0 kNm'));
    expect(line, contains('his statement'));
  });

  test('a designed torque needs no sentence', () {
    expect(torsionStateLine(torsionKnm: 25), isEmpty);
  });

  test('a torque with no steel is still a REVIEW, and keeps the review slot', () {
    final review = torsionReviewLine(torsionKnm: 25, torsion: null);
    expect(review, contains('REVIEW'));
    expect(review, contains('25.0 kNm'));
    // Null and zero are not reviews: they are states, and a state must not
    // displace a beam's own "cannot be reinforced" line.
    expect(torsionReviewLine(torsionKnm: null, torsion: null), isNull);
    expect(torsionReviewLine(torsionKnm: 0, torsion: null), isNull);
  });
}
