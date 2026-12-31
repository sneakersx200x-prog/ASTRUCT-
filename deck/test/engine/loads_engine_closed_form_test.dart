// The areal load chain against arithmetic done by hand.
//
// loads_engine (232 lines) rebuilds his Loads sheet in the app and had no
// numeric test. The chain is short and every step is a cell, so this file
// checks the chain with its own numbers and then checks that the chain
// reproduces the cells his workbook holds for those same numbers.
//
// With g_conc = 25 kN/m3, t = 140 mm, finishes 1.995, plaster 0.4, partitions
// 1, extra 0, roof finishes 2, live 2, roof live 2, and the code's
// gamma_D = 1.4, gamma_L = 1.6:
//
//   self weight  C27  25 * 140 / 1000            = 3.5
//   super dead   C25  1.995 + 0.4 + 1 + 0        = 3.395
//   dead floor   C28  3.5 + 3.395                = 6.895
//   dead roof    C29  3.5 + 2 + 0.4 + 0          = 5.9
//   live         C30 / C31                       = 2 / 2
//   wu floor     C32  1.4 * 6.895 + 1.6 * 2      = 12.853
//   wu roof      C33  1.4 * 5.9 + 1.6 * 2        = 11.46
//   wu           C34  max(C32, C33)              = 12.853
//   ws           C35  6.895 + 2                  = 8.895
//
// and the service ratio the footing sheet divides by is C32 / C35 =
// 12.853 / 8.895 = 1.44496908375492, capped by Tables!C101 = 1.5.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/gravity_combination.dart';
import 'package:astruct/engine/design/loads/loads_engine.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';

LoadsInputs _inputs({
  double? gConc = 25,
  double? tSlab = 140,
  double? finishes = 1.995,
  double? plaster = 0.4,
  double? partitions = 1,
  double? extra = 0,
  double? roofFinishes = 2,
  double? live = 2,
  double? roofLive = 2,
}) => LoadsInputs(
  gConc: gConc ?? 0,
  tSlab: tSlab ?? 0,
  finishes: finishes,
  plaster: plaster,
  partitions: partitions,
  extra: extra,
  roofFinishes: roofFinishes,
  live: live,
  roofLive: roofLive,
);

void main() {
  group('the chain, step by step', () {
    final l = computeLoads(_inputs())!;

    test('self weight is g_conc times the slab, and the dead sum follows', () {
      expect(l.selfWeight, closeTo(3.5, 1e-12));
      expect(l.superDead, closeTo(3.395, 1e-12));
      expect(l.deadFloor, closeTo(6.895, 1e-12));
      // The roof carries the roof finishes and not the floor partitions.
      expect(l.deadRoof, closeTo(5.9, 1e-12));
    });

    test('the ultimate loads are 1.4 D + 1.6 L on both floors', () {
      expect(l.ultimateFloor, closeTo(12.853, 1e-9));
      expect(l.ultimateRoof, closeTo(11.46, 1e-9));
      // 1.4 * 6.895 = 9.653 and 1.6 * 2 = 3.2
      expect(l.ultimateFloor - l.ultimateRoof, closeTo(1.393, 1e-9));
    });

    test('wu is the greater of the two floors, and ws is D + L unfactored', () {
      expect(l.ultimate, closeTo(12.853, 1e-9));
      expect(l.service, closeTo(8.895, 1e-12));
    });

    test('each value carries the cell his sheet stores it in', () {
      expect(LoadsResult.cells['selfWeight'], 'C27');
      expect(LoadsResult.cells['ultimateFloor'], 'C32');
      expect(LoadsResult.cells['service'], 'C35');
      expect(l.byName['ultimate'], closeTo(12.853, 1e-9));
      expect(l.byName.keys.toSet(), LoadsResult.cells.keys.toSet());
    });
  });

  group('wu is a maximum, not the floor', () {
    test('a roof live load that governs is the one that comes out', () {
      // 1.4 * 5.9 + 1.6 * 3 = 8.26 + 4.8 = 13.06 > 12.853
      final l = computeLoads(_inputs(roofLive: 3))!;
      expect(l.ultimateRoof, closeTo(13.06, 1e-9));
      expect(l.ultimate, closeTo(13.06, 1e-9));
      expect(l.ultimateFloor, closeTo(12.853, 1e-9));
    });
  });

  group('the service ratio the footing sheet divides by', () {
    test('it is C32 / C35 = 1.44496908375492, not a constant someone chose',
        () {
      final r = serviceRatioOf(computeLoads(_inputs())!)!;
      expect(r.raw, closeTo(1.44496908375492, 1e-13));
      expect(r.capped, isFalse);
      expect(r.ratio, closeTo(1.44496908375492, 1e-13));
      // The app used to carry this number as a constant on one project.
      expect(r.ratio, isNot(closeTo(1.5, 1e-6)));
    });

    test('the cap is 1.5 and it binds when the live load is the heavier one',
        () {
      // raw = (1.4 * 6.895 + 1.6 * 10) / (6.895 + 10) = 25.653 / 16.895
      //     = 1.518378
      final r = serviceRatioOf(computeLoads(_inputs(live: 10))!)!;
      expect(r.raw, closeTo(1.518378, 1e-6));
      expect(r.capped, isTrue);
      expect(r.ratio, 1.5);
      expect(ServiceRatio.cap, 1.5);
    });

    test('live equal to dead gives exactly 1.5, and the cap binds there too',
        () {
      // (1.4 D + 1.6 D) / 2D = 1.5 for any D, so this is the boundary the code
      // reads as capped: it tests raw >= cap, not raw > cap.
      final r = serviceRatioOf(computeLoads(_inputs(live: 6.895))!)!;
      expect(r.raw, closeTo(1.5, 1e-12));
      expect(r.capped, isTrue);
      expect(r.ratio, 1.5);

      // One step under it and the ratio comes from the loads again.
      final under = serviceRatioOf(computeLoads(_inputs(live: 6.8))!)!;
      expect(under.raw, closeTo(1.499306, 1e-6));
      expect(under.capped, isFalse);
    });

    test('no service load means no ratio, not a division by zero', () {
      final zero = computeLoads(_inputs(
        gConc: 0,
        tSlab: 0,
        finishes: 0,
        plaster: 0,
        partitions: 0,
        extra: 0,
        roofFinishes: 0,
        live: 0,
        roofLive: 0,
      ))!;
      expect(zero.service, 0);
      expect(serviceRatioOf(zero), isNull);
    });
  });

  group('a missing input is not a zero', () {
    test('one missing value and the chain refuses', () {
      expect(computeLoads(_inputs(partitions: null)), isNull);
      expect(computeLoads(_inputs(live: null)), isNull);
      // And the fixture the app ships is complete.
      expect(referenceLoadsInputs().complete, isTrue);
      expect(computeLoads(referenceLoadsInputs()), isNotNull);
    });
  });

  group('the chain reproduces the cells his workbook holds', () {
    test('every reference cell comes out of the app\'s own arithmetic', () {
      final l = computeLoads(referenceLoadsInputs())!;
      final got = l.byName;
      for (final entry in referenceLoads.entries) {
        expect(got[entry.key], closeTo(entry.value, 1e-9),
            reason: 'cell ${LoadsResult.cells[entry.key]} (${entry.key})');
      }
    });

    test('the reference inputs are the ones the sheet was built on', () {
      final i = referenceLoadsInputs();
      expect(i.gConc, referenceInputs['gConc']);
      expect(i.tSlab, referenceInputs['tSlab']);
      expect(i.live, referenceInputs['live']);
      // The factors are the combinations table's now, not two constants in
      // loads_inputs.dart. On these inputs the live is under 75 % of the dead,
      // so (3-2) is the larger equation - and it is not in force, because his
      // sheet's C32 is 1.4 * 6.895 + 1.6 * 2 = 12.853 while (3-2) gives
      // 1.5 * 8.895 = 13.3425. So the pair below is (3-1)'s, asked of the
      // engine: the sheet's own factors, not a constant written here.
      final GravityCombination g = governingGravityCombination(
        deadKnm2: i.gConc * i.tSlab / 1000 + i.finishes! + i.plaster! +
            i.partitions! + i.extra!,
        liveKnm2: i.live!,
      );
      expect(g.deadFactor, referenceInputs['gammaD']);
      expect(g.liveFactor, referenceInputs['gammaL']);
    });
  });
}
