// The flange conditions of cl 6-3-1-9 were computed on every T beam and shown
// nowhere. A row that is never built looks exactly like a beam with no unmet
// condition: the element reads as sound because the check was invisible.
//
// This guard walks the real path the tab walks - the design the engine returns,
// and the list the tab hands to beamVerification - so a condition that stops
// travelling with the design fails here instead of disappearing from the sheet.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/beam_design.dart';
import 'package:astruct/beam_engine.dart';
import 'package:astruct/continuous_beam.dart';
import 'package:astruct/verification/element_checks.dart';
import 'package:astruct/verification/verification_check.dart';

void main() {
  ContinuousBeamResult beam() =>
      ContinuousBeam([const BeamSpan(lengthM: 6.0, wKnm: 25.0)]).solve();

  test('a T beam carries its flange conditions on the design it returns', () {
    final d = designBeamLine(
      beam(),
      const BeamDesignInputs(
        fcu: 30,
        fy: 420,
        flangeWidthMm: 900,
        flangeThicknessMm: 120,
      ),
    );
    expect(d.sectionResult, isNotNull);
    expect(
      d.sectionResult!.flangeConditions,
      isNotEmpty,
      reason: 'the engine computed no flange condition for a T beam',
    );
    // A rectangular beam has no flange, and says so by carrying none.
    final plain = designBeamLine(beam(), const BeamDesignInputs(fcu: 30, fy: 420));
    expect(plain.sectionResult, isNotNull);
    expect(plain.sectionResult!.flangeConditions, isEmpty);
  });

  test('every condition reaches the tab as its own row, with its own verdict',
      () {
    final d = designBeamLine(
      beam(),
      const BeamDesignInputs(
        fcu: 30,
        fy: 420,
        flangeWidthMm: 900,
        flangeThicknessMm: 120,
      ),
    );
    final conditions = d.sectionResult!.flangeConditions;
    final sheet = beamVerification(d, flanges: conditions);
    final rows = sheet.checks
        .where((c) => RegExp(r'^flange_\d+$').hasMatch(c.id))
        .toList();
    expect(
      rows.length,
      conditions.length,
      reason: 'the tab built ${rows.length} rows for ${conditions.length} '
          'conditions',
    );
    for (var i = 0; i < conditions.length; i++) {
      expect(rows[i].id, 'flange_${i + 1}');
      expect(rows[i].limit, conditions[i].clause);
      // A condition the engine judged and did not meet is not a pass, and it is
      // not a blank row either: it carries the word the engine chose.
      if (conditions[i].met == false) {
        expect(rows[i].value, 'not met');
        expect(rows[i].verdict, isNot(CheckVerdict.pass));
      }
    }
    // Without the list there is no row: that is the defect this guards.
    expect(
      beamVerification(d)
          .checks
          .where((c) => RegExp(r'^flange_\d+$').hasMatch(c.id)),
      isEmpty,
    );
  });
}
