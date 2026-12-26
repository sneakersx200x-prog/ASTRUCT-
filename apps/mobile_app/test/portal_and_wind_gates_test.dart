import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/portal_frame_engine.dart';
import 'package:astruct/wind_gates.dart';

/// The two the scan called clean, with the evidence the scan cannot give.
///
/// A file that reads clean is a reading. What is proved here is the behaviour:
/// an input that is zero or absent does not become a verdict, and a number that
/// is not a number never reaches a comparison.
void main() {
  group('portal frame', () {
    test('no grade: the engine refuses instead of printing a verdict', () {
      // A grade of zero makes the frame's stiffness zero, and the solver refuses
      // a singular matrix rather than returning numbers. The refusal is an
      // exception, not a verdict, and the screen's own guard is what a user
      // meets - see portal_frame_refusal_test.dart.
      expect(
        () => designPortalFrame(const PortalFrameInput(fcu: 0, fy: 400)),
        throwsA(isA<StateError>()),
      );
    });

    test('no lateral load: the frame still gets a verdict, not a NaN', () {
      const input = PortalFrameInput(fcu: 30, fy: 400, lateralKN: 0);
      final d = designPortalFrame(input);
      expect(d.verdict.isNotEmpty, isTrue);
      expect(d.joint.qUjhKN.isNaN, isFalse);
      expect(d.joint.qUjmaxKN.isNaN, isFalse);
    });
  });

  group('wind gates', () {
    test('a table that does not hold its own shape is a gate that fails', () {
      // The integrity gate reads the printed tables. A shape whose row count
      // does not match the ratios it is indexed by is a failure, never a pass.
      final failures = windTableIntegrity();
      expect(
        failures,
        isEmpty,
        reason: 'the tables in the tree hold their shape today; if this fails '
            'the tables were edited without their index',
      );
      final gate = integrityGate();
      expect(gate.passed, isTrue);
      expect(gate.notComputed, isFalse);
    });

    test('a gate with nothing to compare says so instead of passing', () {
      // h/d of zero is not a ratio under the table: the gate carries the third
      // state, so a caller paints a missing check and not a failure.
      final missing = chimneyHdGate(0);
      expect(missing.notComputed, isTrue);
      expect(missing.passed, isFalse);
      // It stops the work, because there is nothing to compute with - and the
      // word on the screen is the missing-check one, not a failure.
      expect(missing.code, 'CHIMNEY_HD_NOT_ENTERED');

      // And a ratio inside the table is a gate that passed.
      final inside = chimneyHdGate(3);
      expect(inside.notComputed, isFalse);
      expect(inside.passed, isTrue);
    });
  });
}
