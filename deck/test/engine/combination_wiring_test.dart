// The combination engine against the one combination the designs read today.
//
// Stage one of the wiring: nothing is changed, the engine is run beside
// `factoredKnm2` and the difference is recorded. A design that walks on a new
// envelope before anyone has seen the difference is a design nobody checked.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/combination_engine.dart';
import 'package:astruct/engine/input/project/case_contract.dart';

void main() {
  test('dead and live alone reproduce 1.4 D + 1.6 L', () {
    const double dead = 6.895; // kN/m2, his Loads sheet's dead
    const double live = 2.0;
    final CombinationReport r = runCombinations(
      cases: const <LoadCase>[
        LoadCase(
          name: 'D',
          type: LoadCaseType.dead,
          effects: <String, double>{EffectKeys.axial: dead},
        ),
        LoadCase(
          name: 'L',
          type: LoadCaseType.live,
          effects: <String, double>{EffectKeys.axial: live},
        ),
      ],
      use: null,
    );
    final double factored = 1.4 * dead + 1.6 * live;
    final List<CombinationResult> ultimate =
        r.results.where((x) => x.combination.ultimate).toList();
    expect(ultimate, isNotEmpty);
    final double top = ultimate
        .map((x) => x.values[EffectKeys.axial] ?? double.negativeInfinity)
        .reduce((a, b) => a > b ? a : b);
    // ignore: avoid_print
    print('1.4D + 1.6L = ${factored.toStringAsFixed(3)} kN/m2, engine top '
        '${top.toStringAsFixed(3)} kN/m2 over ${ultimate.length} ultimate '
        'combinations, gates ${r.gates.length}');
    expect(top, closeTo(factored, 1e-9));
  });

  test('what wind adds that the one combination does not', () {
    const double dead = 6.895;
    const double live = 2.0;
    const double windMoment = 30.0; // kNm at the section
    final CombinationReport r = runCombinations(
      cases: const <LoadCase>[
        LoadCase(
          name: 'D',
          type: LoadCaseType.dead,
          effects: <String, double>{EffectKeys.axial: dead},
        ),
        LoadCase(
          name: 'L',
          type: LoadCaseType.live,
          effects: <String, double>{EffectKeys.axial: live},
        ),
        LoadCase(
          name: 'W',
          type: LoadCaseType.wind,
          effects: <String, double>{EffectKeys.momentX: windMoment},
        ),
      ],
      use: null,
    );
    final List<CombinationResult> ultimate =
        r.results.where((x) => x.combination.ultimate).toList();
    final double topMoment = ultimate
        .map((x) => (x.values[EffectKeys.momentX] ?? 0).abs())
        .reduce((a, b) => a > b ? a : b);
    // ignore: avoid_print
    print('wind ${windMoment.toStringAsFixed(1)} kNm: the engine carries '
        '${topMoment.toStringAsFixed(3)} kNm over ${ultimate.length} ultimate '
        'combinations; the one combination carries 0 kNm of wind, so the design '
        'moment is short by ${(topMoment / windMoment * 100).toStringAsFixed(0)} '
        'per cent of the wind alone');
    expect(topMoment, greaterThan(0));
  });
}
