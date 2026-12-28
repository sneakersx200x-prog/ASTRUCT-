// alpha is the building use's, never a default.
//
// (3-5) is U = 1.12 D + alpha L + S, and alpha is 0.25 residential, 0.50 public
// buildings, 1.00 silos, tanks, main stores, bus garages and libraries (203
// p.3-3, item 6). A project with no use stated has no alpha, and then the
// equation is not produced at all: 0.25 on a hospital is a live load at a
// quarter of its value, and a combination that silently picks the residential
// number is the plausible-but-wrong answer this engine exists to refuse.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/combination_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/case_contract.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';

List<LoadCase> _cases() => const <LoadCase>[
      LoadCase(
        name: 'D',
        type: LoadCaseType.dead,
        effects: <String, double>{EffectKeys.axial: 1000},
      ),
      LoadCase(
        name: 'L',
        type: LoadCaseType.live,
        effects: <String, double>{EffectKeys.axial: 200},
      ),
      LoadCase(
        name: 'S',
        type: LoadCaseType.seismic,
        effects: <String, double>{EffectKeys.axial: 900},
      ),
    ];

void main() {
  test('the three uses read the page\'s three numbers', () {
    expect(SeismicActions.alphaFactor(BuildingUse.residential), 0.25);
    expect(SeismicActions.alphaFactor(BuildingUse.general), 0.50);
    expect(SeismicActions.alphaFactor(BuildingUse.longTerm), 1.00);
  });

  test('(3-5) carries the use\'s own alpha', () {
    for (final BuildingUse use in BuildingUse.values) {
      final CombinationReport r =
          runCombinations(cases: _cases(), use: use, includeServiceability: false);
      final CombinationResult? c35 = r.results
          .where((CombinationResult x) => x.combination.id == '3-5')
          .firstOrNull;
      expect(c35, isNotNull, reason: '${use.name}: no (3-5)');
      // 1.12 x 1000 + alpha x 200 + 300.
      final double expected =
          1.12 * 1000 + SeismicActions.alphaFactor(use) * 200 + 900;
      expect(c35!.values[EffectKeys.axial], closeTo(expected, 1e-6),
          reason: '${use.name}: the live load is not at the page\'s alpha');
    }
  });

  test('no use stated means no alpha, and (3-5) is not produced', () {
    final CombinationReport r = runCombinations(
      cases: _cases(),
      use: null,
      includeServiceability: false,
    );
    expect(
      r.results.where((CombinationResult x) => x.combination.id == '3-5'),
      isEmpty,
      reason: 'a combination was produced on an alpha nobody stated',
    );
    expect(r.gates.map((CombinationGate g) => g.message).join(' '),
        contains('α'));
  });

  test('a quarter against the whole live load, on the same building', () {
    final CombinationReport residential = runCombinations(
      cases: _cases(),
      use: BuildingUse.residential,
      includeServiceability: false,
    );
    final CombinationReport storage = runCombinations(
      cases: _cases(),
      use: BuildingUse.longTerm,
      includeServiceability: false,
    );
    double axial(CombinationReport r, String id) => r.results
        .firstWhere((CombinationResult x) => x.combination.id == id)
        .values[EffectKeys.axial]!;
    // ignore: avoid_print
    print('(3-5) axial: residential ${axial(residential, "3-5").toStringAsFixed(0)}'
        ' kN, storage ${axial(storage, "3-5").toStringAsFixed(0)} kN');
    expect(axial(storage, '3-5'), greaterThan(axial(residential, '3-5')));
  });
}
