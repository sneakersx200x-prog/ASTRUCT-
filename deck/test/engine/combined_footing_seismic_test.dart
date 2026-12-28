// The combined footing under the seismic combination: 0.90 D - Ev, applied
// twice, once per column.
//
// A footing under two columns stands on two different numbers: each column
// carries its own dead and its own share of the vertical action. The sum is what
// the footing is designed for, and the two shares are kept apart because
// averaging them would be a number neither column brings.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/results/footing_seismic.dart';

const _base = CombinedFootingInput(
  dead1Kn: 400,
  dead2Kn: 900,
  p1Kn: 1500,
  p2Kn: 2500,
  qAllKnm2: 200,
  fcu: 30,
  fy: 400,
  // Stated, not defaulted: E_soil decides rigid against flexible, and the
  // input no longer carries the app's own 20 MPa.
  eSoilKnm2: 20000,
);

const _seismic = FootingSeismic(evKN: 120, use: BuildingUse.residential);

void main() {
  test('each column keeps its own share, and the sum is the footing', () {
    final design = CombinedFootingDesign.tryFrom(
      _base,
      seismic: _seismic,
      deadTotalKN: 5000,
    )!;
    final share1 = 120 * 400 / 5000;
    final share2 = 120 * 900 / 5000;
    expect(design.seismicAxial1KN, closeTo(0.90 * 400 - share1, 1e-9));
    expect(design.seismicAxial2KN, closeTo(0.90 * 900 - share2, 1e-9));
    expect(design.seismicAxial1KN, isNot(design.seismicAxial2KN));
    expect(
      design.seismicAxialKN,
      closeTo(0.90 * 1300 - 120 * 1300 / 5000, 1e-9),
    );
    expect(
      design.seismicAxialKN,
      closeTo(design.seismicAxial1KN! + design.seismicAxial2KN!, 1e-9),
    );
    expect(design.seismicReason, isNull);
  });

  test('no dead on the first column: not computed, and it says which', () {
    const input = CombinedFootingInput(
      dead1Kn: null,
      dead2Kn: 900,
      qAllKnm2: 200,
      fcu: 30,
      fy: 400,
      eSoilKnm2: 20000,
    );
    final design = CombinedFootingDesign.tryFrom(
      input,
      seismic: _seismic,
      deadTotalKN: 5000,
    )!;
    expect(design.seismicAxial1KN, isNull);
    expect(design.seismicAxialKN, isNull);
    expect(design.seismicReason, contains('first column'));
  });

  test('no D_total: not computed, and it says which', () {
    final design = CombinedFootingDesign.tryFrom(_base, seismic: _seismic)!;
    expect(design.seismicAxialKN, isNull);
    expect(design.seismicReason, contains('D_total'));
  });

  test('no seismic case: not computed, and it says which', () {
    final design = CombinedFootingDesign.tryFrom(_base, deadTotalKN: 5000)!;
    expect(design.seismicAxialKN, isNull);
    expect(design.seismicReason, contains('no seismic case'));
  });

  test('a run that produced no Ev says the run\'s own reason', () {
    const refused = FootingSeismic(
      evKN: null,
      use: BuildingUse.residential,
      reason: 'the spectrum cannot be formed: the soil class is not stated',
    );
    final design = CombinedFootingDesign.tryFrom(
      _base,
      seismic: refused,
      deadTotalKN: 5000,
    )!;
    expect(design.seismicAxialKN, isNull);
    expect(design.seismicReason, contains('soil class'));
  });
}
