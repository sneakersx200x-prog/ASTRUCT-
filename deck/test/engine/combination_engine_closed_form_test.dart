// The load combinations against the clause's own arithmetic, by hand.
//
// ECP 203-2025 cl. 3-2-1-1, pp.3-2 to 3-4, equations (3-1) to (3-14). The
// module had no test that asserted a number before this file, and it is the one
// module every design passes through.
//
// The cases below are one storey's worth of numbers, chosen so every factor
// lands on a different value:
//
//   D   N 1000, Mx 200      L   N 400, Mx 80
//   W   N 0,    Mx 500      S   N 0,   Mx 600
//   use residential, so alpha = 0.25 (203 p.3-3, table 8-7 for the same answer)
//
// Worked by hand, on Mx:
//   3-1   1.40*200 + 1.60*80                    = 408
//   3-2   1.50*(200 + 80)                       = 420
//   3-4   1.12*200 + 1.28*80 + 1.28*500         = 966.4
//   3-5   1.12*200 + 0.25*80 + 1.00*600         = 844
//   3-6   0.90*200                              = 180
//   3-8   0.90*200 + 1.30*500                   = 830
//   3-9   0.90*200 + 600                        = 780
//   3-13-a 200 + 80                             = 280
//   3-13-b 200 + 80 + 500                       = 780
//   3-13-c 200 + (0.25/1.20)*80 + 600/1.40      = 645.238
//   3-14-a 0.90*200                             = 180
//   3-14-b 0.90*200 + 500                       = 680
//
// and on N, where the (3-1) floor is the thing to watch:
//   3-1 2040, 3-2 2100, 3-4 1632 -> floored to 2040, 3-5 1220 -> floored to
//   2040, 3-6 900, 3-8 900, 3-9 900.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/combination_engine.dart';
import 'package:astruct/engine/input/project/case_contract.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart'
    show BuildingUse;

const dead = LoadCase(
  name: 'D',
  type: LoadCaseType.dead,
  effects: {EffectKeys.axial: 1000, EffectKeys.momentX: 200},
);
const live = LoadCase(
  name: 'L',
  type: LoadCaseType.live,
  effects: {EffectKeys.axial: 400, EffectKeys.momentX: 80},
);
const wind = LoadCase(
  name: 'W',
  type: LoadCaseType.wind,
  effects: {EffectKeys.momentX: 500},
);
const quake = LoadCase(
  name: 'S',
  type: LoadCaseType.seismic,
  effects: {EffectKeys.momentX: 600},
);

CombinationReport run({
  List<LoadCase> cases = const [dead, live, wind, quake],
  BuildingUse? use = BuildingUse.residential,
  bool serviceability = true,
}) =>
    runCombinations(
      cases: cases,
      use: use,
      deadTotalKN: 1000,
      liveTotalKN: 400,
      includeServiceability: serviceability,
    );

CombinationResult byId(CombinationReport r, String id) =>
    r.results.firstWhere((c) => c.combination.id == id);

void main() {
  group('the twelve equations, on a complete set of cases', () {
    final r = run();

    test('every equation whose cases are present is produced', () {
      final ids = r.results.map((c) => c.combination.id).toList();
      // 3-3 needs E, 3-7 needs E, 3-10 needs T, 3-12 needs K: four are not
      // produced because the case is not there. 3-11 is a floor, not a row.
      expect(ids, [
        '3-1', '3-2', '3-4', '3-5', '3-6', '3-8', '3-9', //
        '3-13-a', '3-13-b', '3-13-c', '3-14-a', '3-14-b',
      ]);
      expect(r.results.length, 12);
    });

    test('3-1 is 1.40 D + 1.60 L: 408 kN.m and 2040 kN', () {
      final c = byId(r, '3-1');
      expect(c.values[EffectKeys.momentX], closeTo(408, 1e-9));
      expect(c.values[EffectKeys.axial], closeTo(2040, 1e-9));
    });

    test('3-2 is 1.50 (D + L), and it applies because L is under 0.75 D', () {
      final c = byId(r, '3-2');
      expect(c.values[EffectKeys.momentX], closeTo(420, 1e-9));
      expect(c.values[EffectKeys.axial], closeTo(2100, 1e-9));
    });

    test('3-4 is 0.80 (1.40 D + 1.60 L + 1.60 W): 966.4 kN.m', () {
      final c = byId(r, '3-4');
      expect(c.values[EffectKeys.momentX], closeTo(966.4, 1e-9));
    });

    test('3-5 carries alpha = 0.25 on the live load: 844 kN.m', () {
      final c = byId(r, '3-5');
      expect(c.values[EffectKeys.momentX], closeTo(844, 1e-9));
      expect(c.combination.label, contains('0.25'));
    });

    test('3-6 is 0.90 D, the stability alternative: 180 kN.m', () {
      expect(byId(r, '3-6').values[EffectKeys.momentX], closeTo(180, 1e-9));
    });

    test('3-8 is 0.90 D + 1.30 W: 830 kN.m', () {
      expect(byId(r, '3-8').values[EffectKeys.momentX], closeTo(830, 1e-9));
    });

    test('3-9 is 0.90 D + S: 780 kN.m, and 3-6 keeps its 0.90 D', () {
      expect(byId(r, '3-9').values[EffectKeys.momentX], closeTo(780, 1e-9));
    });

    test('3-13-c divides the live by 1.20 and the seismic by 1.40', () {
      // 200 + 0.208333*80 + 428.571 = 645.238
      expect(
        byId(r, '3-13-c').values[EffectKeys.momentX],
        closeTo(645.2380952, 1e-6),
      );
    });

    test('the serviceability set is D + L, D + L + W and the two 0.90 D rows',
        () {
      expect(byId(r, '3-13-a').values[EffectKeys.momentX], closeTo(280, 1e-9));
      expect(byId(r, '3-13-b').values[EffectKeys.momentX], closeTo(780, 1e-9));
      expect(byId(r, '3-14-a').values[EffectKeys.momentX], closeTo(180, 1e-9));
      expect(byId(r, '3-14-b').values[EffectKeys.momentX], closeTo(680, 1e-9));
    });
  });

  group('the (3-1) floor', () {
    final r = run();

    test('a maximum-load equation below 3-1 is raised to it and says so', () {
      // 3-4 on N is 1.12*1000 + 1.28*400 = 1632, under 3-1's 2040.
      final c = byId(r, '3-4');
      expect(c.values[EffectKeys.axial], closeTo(2040, 1e-9));
      expect(c.floorGoverns, isTrue);
      expect(c.values[EffectKeys.momentX], closeTo(966.4, 1e-9),
          reason: 'the floor lifts the whole row to 3-1, and 3-1 is lower here');
    });

    test('the 0.90 D alternatives are not floored: their point is the 0.90', () {
      expect(byId(r, '3-6').values[EffectKeys.axial], closeTo(900, 1e-9));
      expect(byId(r, '3-6').floorGoverns, isFalse);
      expect(byId(r, '3-9').values[EffectKeys.axial], closeTo(900, 1e-9));
    });
  });

  group('the envelope keeps both ends', () {
    final r = run();

    test('the largest moment comes from 3-4 at 966.4 and names its equation',
        () {
      final max = r.envelopeMax[EffectKeys.momentX]!;
      expect(max.value, closeTo(966.4, 1e-9));
      expect(max.combinationId, '3-4');
    });

    test('the smallest moment is 180 and it is a 0.90 D row, not zero', () {
      final min = r.envelopeMin[EffectKeys.momentX]!;
      expect(min.value, closeTo(180, 1e-9));
      expect(['3-6', '3-14-a'], contains(min.combinationId));
    });

    test('the largest axial is 3-2 at 2100, above the floored rows', () {
      final max = r.envelopeMax[EffectKeys.axial]!;
      expect(max.value, closeTo(2100, 1e-9));
      expect(max.combinationId, '3-2');
      expect(r.envelopeMin[EffectKeys.axial]!.value, closeTo(900, 1e-9));
    });
  });

  group('what is missing is named, never silently dropped', () {
    test('no seismic case and no use: the three alpha equations are absent',
        () {
      final r = run(cases: const [dead, live, wind], use: null);
      final ids = r.results.map((c) => c.combination.id).toList();
      expect(ids, isNot(contains('3-5')));
      expect(ids, isNot(contains('3-9')));
      expect(ids, isNot(contains('3-13-c')));
      expect(ids, contains('3-4'));
      expect(r.results.length, 9);
    });

    test('no wind case: the four wind equations are absent', () {
      final r = run(cases: const [dead, live, quake]);
      final ids = r.results.map((c) => c.combination.id).toList();
      expect(ids, isNot(contains('3-4')));
      expect(ids, isNot(contains('3-8')));
      expect(ids, isNot(contains('3-13-b')));
      expect(ids, isNot(contains('3-14-b')));
      expect(r.results.length, 8);
    });

    test('a seismic case with no use is a gate about alpha, not a guess', () {
      final r = run(cases: const [dead, live, quake], use: null);
      expect(r.gates.any((g) => g.message.contains('α')), isTrue);
      expect(r.results.any((c) => c.combination.id == '3-5'), isFalse);
    });

    test('an incomplete case is kept out of every combination, with its reason',
        () {
      final broken = LoadCase(
        name: 'W-broken',
        type: LoadCaseType.wind,
        effects: const {EffectKeys.momentX: 500},
        complete: false,
        reason: 'the wind run did not finish',
      );
      final r = run(cases: [dead, live, broken, quake]);
      expect(r.gates.any((g) => g.message.contains('W-broken')), isTrue);
      expect(r.results.any((c) => c.combination.id == '3-4'), isFalse);
    });

    test('no dead case at all is a gate, because every equation carries D', () {
      final r = run(cases: const [live, wind]);
      expect(r.gates.any((g) => g.message.contains('D')), isTrue);
      expect(r.results, isEmpty);
    });
  });

  group('alternatives are enumerated, never summed', () {
    test('two winds each take their own combinations and the envelope takes '
        'the larger, not the sum', () {
      const east = LoadCase(
        name: 'W-east',
        type: LoadCaseType.wind,
        effects: {EffectKeys.momentX: 500},
        alternative: true,
      );
      const west = LoadCase(
        name: 'W-west',
        type: LoadCaseType.wind,
        effects: {EffectKeys.momentX: 400},
        alternative: true,
      );
      final r = run(cases: const [dead, live, east, west, quake]);
      // Two wind cases, so 3-4 appears twice: once on each direction.
      final windRows =
          r.results.where((c) => c.combination.id == '3-4').toList();
      expect(windRows.length, 2);
      expect(
        windRows.map((c) => c.values[EffectKeys.momentX]).toSet(),
        {closeTo(966.4, 1e-9), closeTo(838.4, 1e-9)},
      );
      // The sum of the two winds would be 1.28*900 = 1152 on top of the rest;
      // no row may carry it.
      for (final row in windRows) {
        expect(row.values[EffectKeys.momentX], lessThan(1000));
      }
      expect(r.envelopeMax[EffectKeys.momentX]!.value, closeTo(966.4, 1e-9));
    });
  });
}
