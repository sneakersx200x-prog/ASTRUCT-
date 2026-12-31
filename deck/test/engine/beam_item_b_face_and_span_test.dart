// cl 6-8-2-3-1 (ب), printed p.6-86 (PDF 279), read on the page: at the face of
// the support the positive-moment capacity is not less than 50 % of the
// negative-moment capacity, and in every case the capacity in the span is not
// less than a quarter of the greatest corresponding capacity at the face.
//
// The clause is written for a beam of a frame detailed to ADEQUATE ductility.
// On any other beam both rows are NOT APPLICABLE - a beam judged against a
// clause that does not govern it is the same defect as a column rule printed on
// a beam.
//
// The span row is REVIEW and never PASS: the engine draws no curtailment, so the
// span carries the steel the face carries and the ratio is 1.00 by construction.
// A row that went green on its own assumption is what this check exists to stop.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_checks.dart';
import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

BeamResult _beam({bool? seismic, DuctilityLevel? ductility}) => designBeamLine(
  ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 40)]).solve(),
  BeamDesignInputs(
    coverMm: testCoverMm,
    fcu: 30,
    fy: 420,
    widthMm: 300,
    seismicBeam: seismic,
    ductility: ductility,
  ),
)!.result!;

Check _row(BeamResult r, String id) =>
    beamChecks(r).firstWhere((Check c) => c.id == id);

void main() {
  test('a ductile-frame beam carries both rows of item (ب)', () {
    final BeamResult r =
        _beam(seismic: true, ductility: DuctilityLevel.adequate);
    expect(r.ductileFrameBeam, isTrue);

    final Check face = _row(r, 'face_positive_of_negative');
    expect(face.verdict, isNot(CheckVerdict.notApplicable));
    expect(face.value, closeTo(r.muLimBottom, 1e-9));
    expect(face.limit, closeTo(0.5 * r.muLimTop, 1e-9));
    expect(face.source.toString(), contains('6-8-2-3-1'));
    expect(face.source.toString(), contains('6-86'));

    final Check span = _row(r, 'span_resistance_of_face');
    expect(span.verdict, CheckVerdict.review,
        reason: 'no curtailment is drawn, so the ratio is 1.00 by construction '
            'and the row may not read as a pass');
    expect(span.limit, closeTo(0.25 * (r.muLimTop > r.muLimBottom
        ? r.muLimTop
        : r.muLimBottom), 1e-9));
    expect(span.noteEn, contains('no curtailment is drawn'));
  });

  test('a beam outside a ductile frame is not judged against the clause', () {
    final BeamResult r = _beam();
    expect(r.ductileFrameBeam, isFalse);
    expect(_row(r, 'face_positive_of_negative').verdict,
        CheckVerdict.notApplicable);
    expect(_row(r, 'span_resistance_of_face').verdict, CheckVerdict.notApplicable);
    // And no value is printed: a NOT APPLICABLE row with a number reads as a
    // measurement somebody made.
    expect(_row(r, 'face_positive_of_negative').value, isNull);
    expect(_row(r, 'span_resistance_of_face').value, isNull);
  });
}
