// The card, not a helper: a section that cannot carry its moment must reach the
// reader as a refusal, and a card with a failing row must never say every check
// passed.
//
// The first version of this file asked momentCapacityAdequateFor whether 99 was
// short of 100 - a function that computes the verdict itself, so the test
// computed the same answer twice and proved nothing. Two mutations were run
// against the tree while it was green: beam_design.dart's section search made
// to accept any section, and beam_checks.dart's not-passing count made zero.
// Neither moved a test. These read the two places the card reads.
import 'package:astruct/engine/design/beam/beam_checks.dart';
import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:astruct/screens/beams/beams_screen.dart' show beamVerdictFor;
import 'package:flutter_test/flutter_test.dart';

Check _row(String id, CheckVerdict v) => Check(
      id: id,
      nameKey: id,
      verdict: v,
      source: const SourceRef.code('4-2-1-2-3'),
    );

void main() {
  test('a beam that cannot carry its moment is refused, not sized', () {
    // 5000 kNm: past what any section up to 1400 mm deep carries, so the search
    // has no candidate at all and the design has no section to print. (500 kNm
    // under a 300 mm headroom cap is NOT this case: the engine deliberately
    // steps past the cap and says the section eats the storey, which is a
    // design with a note, not a refusal.)
    const BeamSpan span = BeamSpan(lengthM: 6, wKnm: 20);
    final ContinuousBeamResult r = ContinuousBeamResult(
      const <BeamSpan>[span, span],
      const <double>[0, -5000, 0],
      const <double>[60, 120, 60],
      <BeamSpanResult>[
        BeamSpanResult(span, 0, -5000,
            const <BeamPoint>[BeamPoint(0, 60, 0, null), BeamPoint(6, -60, -5000, null)],
            60, 60, 5000, -5000),
        BeamSpanResult(span, -5000, 0,
            const <BeamPoint>[BeamPoint(0, 60, -5000, null), BeamPoint(6, -60, 0, null)],
            60, 60, 5000, -5000),
      ],
    );
    final BeamDesign d = designBeamLine(
      r,
      const BeamDesignInputs(
        fcu: 30,
        fy: 400,
        coverMm: 50,
        maxDepthMm: 300,
      ),
    );
    expect(d.depthMm, 0,
        reason: 'a section was sized for 5000 kNm: '
            '${d.depthMm} x ${d.widthMm}');
    // And the line the card prints for it says the section was not sized.
    expect(d.assumptions.join(' ').toLowerCase(), contains('not sized'));
  });

  test('a card with a failing row never says every check passed', () {
    final List<Check> rows = <Check>[
      _row('moment-capacity', CheckVerdict.fail),
      _row('shear', CheckVerdict.pass),
    ];
    final v = beamVerdictFor(rows);
    expect(v.verdict, CheckVerdict.fail);
    expect(v.name, isNot('All checks pass'),
        reason: 'a failing row read as: ${v.name}');
    // And the count the card is built from is the count of the rows.
    expect(beamRowsNotPassing(rows), 1);
    // A card whose rows all pass still says so - the sentence is not simply
    // always a failure.
    final v2 = beamVerdictFor(<Check>[
      _row('moment-capacity', CheckVerdict.pass),
      _row('shear', CheckVerdict.pass),
    ]);
    expect(v2.verdict, CheckVerdict.pass);
    expect(beamRowsNotPassing(<Check>[
      _row('moment-capacity', CheckVerdict.pass),
    ]), 0);
  });
}
