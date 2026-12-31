// The verdict has to tell two frames apart.
//
// It did not. Every one of twenty combinations came back non-OK, because the
// check that decided it asked for the beam's full development length through
// the column - 943 mm on a 16 mm bar at fcu 30 and fy 400 - against a column
// depth less its cover. No frame has a 993 mm column, so the check failed on
// every frame, and a verdict that is always the same is not a verdict.
//
// The clause that governs the bar through the joint is 6-8-2-3-2 item b on
// printed p.6-87: the column's dimension along the beam is not less than 20
// times the largest beam bar running through it. A 500 mm column meets that for
// a 16 mm bar with 180 mm to spare, and a 300 mm one does not. That is a rule a
// frame can pass and a frame can fail.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/portal_frame_engine.dart';

void main() {
  test('a sound frame passes, and the full L_d is a note under it', () {
    // Three bars on the column face: the two-bar default is over its
    // interaction diagram at 105 % on this head, which is a column question and
    // not this test's, so the frame here is one whose column carries its load.
    final PortalFrameDesign d = designPortalFrame(
        const PortalFrameInput(fcu: 30, fy: 400, columnFaceBars: 3));
    // WORKING is this engine's word for 'every check ran and passed'; REVIEW
    // and FAIL are the two that do not.
    expect(d.verdict, 'WORKING',
        reason: '500 mm column against 20 x 16 = 320 mm is the clause met');
    // The app's own, stricter demand is still said out loud - and it says whose
    // demand it is, because no clause asks for it.
    expect(d.reason, contains('app policy, not a clause'));
    // The numbers are the design's own, not a literal copied into the test: a
    // development length that moves with the code's factors must not fail this
    // test for the right reason.
    expect(d.reason,
        contains(d.continuity.beamTopLdReducedMm.toStringAsFixed(0)));
    expect(d.reason, contains('320'));
  });

  test('a column thinner than 20 phi is REVIEW, with the clause named', () {
    final PortalFrameDesign d = designPortalFrame(
      const PortalFrameInput(
          fcu: 30, fy: 400, columnFaceBars: 3, columnDepthMm: 300),
    );
    expect(d.verdict, 'REVIEW');
    expect(d.reason, contains('6-8-2-3-2 item b'));
    expect(d.reason, contains('p.6-87'));
    expect(d.reason, contains('320'));
  });

  test('a real defect still fails', () {
    final PortalFrameDesign d = designPortalFrame(
      const PortalFrameInput(
          fcu: 30, fy: 400, columnFaceBars: 3, beamDepthMm: 250),
    );
    expect(d.verdict, isNot('WORKING'), reason: d.reason);
  });

  test('the verdict tells the combinations apart', () {
    const PortalFrameInput base =
        PortalFrameInput(fcu: 30, fy: 400, columnFaceBars: 3);
    final Set<String> verdicts = <String>{};
    int ok = 0;
    for (final double span in <double>[4, 5, 6, 7, 8]) {
      for (final double c2 in <double>[300, 400, 500, 600]) {
        final PortalFrameDesign d =
            designPortalFrame(base.copyWith(spanM: span, columnDepthMm: c2));
        verdicts.add(d.verdict);
        if (d.verdict == 'WORKING') ok++;
      }
    }
    expect(ok, greaterThan(0),
        reason: 'a sound frame must be able to come out WORKING');
    expect(verdicts.length, greaterThan(1),
        reason: 'a verdict that never changes is not a verdict: $verdicts');
  });
}
