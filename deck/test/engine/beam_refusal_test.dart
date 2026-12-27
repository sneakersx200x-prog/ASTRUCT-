// A beam no section carries is refused with its numbers, not returned with a
// depth of zero.
//
// The engine never designs compression steel: it grows the section until the
// beam stays singly reinforced, and it used to stop at 1400 x 400 and hand back
// a BeamDesign with depthMm: 0, the reason in an English sentence in
// `assumptions` that nothing read. A caller that checked `depthMm <= 0` ended its
// loop and kept whatever the previous pass produced.
//
// Now the cap is an input and the answer is an Outcome: either the design, or
// notEnoughCapacity with the moment asked for, the most the largest section the
// cap allows carries, the shortfall, and the cap that was tried.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/input/tools/outcome.dart';

ContinuousBeamResult _oneSpan() {
  const span = BeamSpan(lengthM: 6, wKnm: 20);
  return ContinuousBeamResult(
    const [span],
    const [0, 0],
    const [60, 60],
    [
      BeamSpanResult(span, 0, 0, const [], 60, 60, 90, 0),
    ],
  );
}

BeamDesignInputs _inputs({
  double moment = 200,
  double maxSearchDepthMm = 1400,
  double maxSearchWidthMm = 400,
}) => BeamDesignInputs(
  fcu: 30,
  fy: 400,
  coverMm: 40,
  bottomBarMm: 16,
  topBarMm: 12,
  stirrupMm: 8,
  momentOverrideKNm: moment,
  hoggingOverrideKNm: moment * 0.8,
  shearOverrideKN: moment / 3,
  maxSearchDepthMm: maxSearchDepthMm,
  maxSearchWidthMm: maxSearchWidthMm,
);

void main() {
  test('a section that works comes back settled', () {
    final o = designBeamLine(_oneSpan(), _inputs());
    expect(o, isA<Settled<BeamDesign>>());
    switch (o) {
      case Settled(:final value):
        expect(value.depthMm, greaterThan(0));
        expect(value.asPosMm2, greaterThan(0));
      case Refused():
        fail('a 200 kNm beam on a 6 m span has a section');
    }
  });

  test('a moment no allowed section carries is refused with its numbers', () {
    final o = designBeamLine(_oneSpan(), _inputs(moment: 5000));
    expect(o, isA<Refused<BeamDesign>>());
    switch (o) {
      case Settled():
        fail('5000 kNm has no section inside a 1400 x 400 cap');
      case Refused(:final code, :final numbers, :final detail):
        expect(code, RefusalCode.notEnoughCapacity);
        expect(numbers[RefusalKeys.required], 5000);
        expect(numbers[RefusalKeys.limit], 1400);
        final provided = numbers[RefusalKeys.provided]!;
        expect(provided, greaterThan(0));
        expect(provided, lessThan(5000));
        expect(
          numbers[RefusalKeys.shortfall],
          closeTo(5000 - provided, 1e-9),
        );
        expect(detail, contains('1400'));
    }
  });

  test('the refusal names the cap it actually used', () {
    // A 500 mm cap on a moment that a 1400 mm section would carry.
    final o = designBeamLine(
      _oneSpan(),
      _inputs(moment: 900, maxSearchDepthMm: 500),
    );
    expect(o, isA<Refused<BeamDesign>>());
    switch (o) {
      case Refused(:final numbers, :final detail):
        expect(numbers[RefusalKeys.limit], 500);
        expect(detail, contains('500'));
      case Settled():
        fail('900 kNm does not fit a 500 mm deep section');
    }
  });

  test('no depth of zero is ever returned as a design', () {
    for (final moment in [200.0, 900.0, 5000.0, 20000.0]) {
      final o = designBeamLine(_oneSpan(), _inputs(moment: moment));
      switch (o) {
        case Settled(:final value):
          expect(value.depthMm, greaterThan(0), reason: 'moment $moment');
        case Refused():
          // A refusal is allowed; a zero-depth design is not.
          expect(true, isTrue);
      }
    }
  });
}
