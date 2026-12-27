// The strut-and-tie capacities of ECP 203-2025 6-11, held to hand arithmetic.
//
// Every expected number below is worked out from the printed equation on the
// page named beside it, not from the engine: f_cd = 0.67 beta_s f_cu / 1.6 for
// f_cu = 35 is 0.67 * 35 / 1.6 = 14.65625 N/mm2, and the rest follow from it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/strut_and_tie/strut_and_tie_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';

void main() {
  group('the concrete stresses, Eq [6-71] and Eq [6-74]', () {
    test('beta_s is the clause\'s five values, Eq [6-71] p.6-107', () {
      expect(StrutShape.prismatic.betaS, 1.00);
      expect(StrutShape.bottleParallelToCracks.betaS, 0.70);
      expect(StrutShape.bottleInclinedToCracks.betaS, 0.60);
      expect(StrutShape.tensionMember.betaS, 0.40);
      expect(StrutShape.other.betaS, 0.60);
    });

    test('f_cd = 0.67 beta_s f_cu / 1.6 at f_cu 35', () {
      // 0.67 * 35 / 1.6
      expect(
        strutConcreteStress(fcuNPerMm2: 35, shape: StrutShape.prismatic),
        closeTo(14.65625, 1e-9),
      );
      // 0.67 * 0.70 * 35 / 1.6
      expect(
        strutConcreteStress(
          fcuNPerMm2: 35,
          shape: StrutShape.bottleParallelToCracks,
        ),
        closeTo(10.259375, 1e-9),
      );
      // 0.67 * 0.60 * 35 / 1.6
      expect(
        strutConcreteStress(
          fcuNPerMm2: 35,
          shape: StrutShape.bottleInclinedToCracks,
        ),
        closeTo(8.79375, 1e-9),
      );
      // 0.67 * 0.40 * 35 / 1.6
      expect(
        strutConcreteStress(fcuNPerMm2: 35, shape: StrutShape.tensionMember),
        closeTo(5.8625, 1e-9),
      );
    });

    test('the node\'s beta_n is 1.0 / 0.8 / 0.6, Eq [6-74] p.6-110', () {
      expect(NodeType.ccc.betaN, 1.0);
      expect(NodeType.cct.betaN, 0.8);
      expect(NodeType.ctt.betaN, 0.6);
      expect(NodeType.ttt.betaN, 0.6);

      expect(
        nodeConcreteStress(fcuNPerMm2: 35, nodeType: NodeType.ccc),
        closeTo(14.65625, 1e-9),
      );
      // 0.67 * 0.80 * 35 / 1.6
      expect(
        nodeConcreteStress(fcuNPerMm2: 35, nodeType: NodeType.cct),
        closeTo(11.725, 1e-9),
      );
      // 0.67 * 0.60 * 35 / 1.6
      expect(
        nodeConcreteStress(fcuNPerMm2: 35, nodeType: NodeType.ctt),
        closeTo(8.79375, 1e-9),
      );
      expect(
        nodeConcreteStress(fcuNPerMm2: 35, nodeType: NodeType.ttt),
        closeTo(8.79375, 1e-9),
      );
    });

    test('a C-C-T node takes 1.0 when the tie is anchored mechanically', () {
      // «ويمكن استخدام β_n = 1.0 في هذه العقد إذا امتد الشداد خلال العقدة وتم
      // ربطه بوسيلة ميكانيكية كما بالشكل (6-54)» - ص.6-110
      expect(
        nodeConcreteStress(
          fcuNPerMm2: 35,
          nodeType: NodeType.cct,
          tieAnchoredMechanically: true,
        ),
        closeTo(14.65625, 1e-9),
      );
      // and only for C-C-T: the other types are unchanged by the flag.
      expect(
        nodeConcreteStress(
          fcuNPerMm2: 35,
          nodeType: NodeType.ctt,
          tieAnchoredMechanically: true,
        ),
        closeTo(8.79375, 1e-9),
      );
    });
  });

  group('the three capacities', () {
    test('strut without longitudinal steel is f_cd A_c, Eq [6-69]', () {
      final f = strutCapacity(
        fcuNPerMm2: 35,
        shape: StrutShape.prismatic,
        acMm2: 50000,
      );
      expect(f, closeTo(14.65625 * 50000, 1e-6));
    });

    test('strut with longitudinal steel adds A_s f_y / 1.3, Eq [6-70]', () {
      final f = strutCapacity(
        fcuNPerMm2: 35,
        shape: StrutShape.prismatic,
        acMm2: 50000,
        asMm2: 1000,
        fyNPerMm2: 420,
      );
      // 14.65625 * 50000 + 1000 * 420 / 1.3
      expect(f, closeTo(732812.5 + 323076.923076923, 1e-3));
    });

    test('the strut takes the smaller of its own f_cd and the node\'s', () {
      // Eq [6-69]'s where-clause, ص.6-107: f_cd is the smaller of Eq [6-71] and
      // Eq [6-74]. A prismatic strut into a C-C-T node: the node governs.
      final f = strutCapacity(
        fcuNPerMm2: 35,
        shape: StrutShape.prismatic,
        acMm2: 50000,
        fcdAtNode: nodeConcreteStress(
          fcuNPerMm2: 35,
          nodeType: NodeType.cct,
        ),
      );
      expect(f, closeTo(11.725 * 50000, 1e-6));
    });

    test('the tie is A_s f_y / 1.15, Eq [6-72]', () {
      expect(
        tieCapacity(asMm2: 1000, fyNPerMm2: 420),
        closeTo(420000 / 1.15, 1e-6),
      );
      expect(
        tieCapacity(asMm2: 2454, fyNPerMm2: 420),
        closeTo(2454 * 420 / 1.15, 1e-6),
      );
    });

    test('the node is A_cn f_cd, Eq [6-73]', () {
      expect(
        nodeCapacity(
          fcuNPerMm2: 35,
          nodeType: NodeType.ccc,
          acnMm2: 40000,
        ),
        closeTo(14.65625 * 40000, 1e-6),
      );
      expect(
        nodeCapacity(
          fcuNPerMm2: 35,
          nodeType: NodeType.cct,
          acnMm2: 40000,
        ),
        closeTo(11.725 * 40000, 1e-6),
      );
      expect(
        nodeCapacity(
          fcuNPerMm2: 35,
          nodeType: NodeType.cct,
          acnMm2: 40000,
          tieAnchoredMechanically: true,
        ),
        closeTo(14.65625 * 40000, 1e-6),
      );
      expect(
        nodeCapacity(
          fcuNPerMm2: 35,
          nodeType: NodeType.ttt,
          acnMm2: 40000,
        ),
        closeTo(8.79375 * 40000, 1e-6),
      );
    });
  });

  group('the steel ceiling of 420', () {
    test('f_y above the cap is taken as 420, Eq [6-70] p.6-107', () {
      expect(steelStress(500, 420), 420);
      expect(steelStress(420, 420), 420);
      expect(steelStress(400, 420), 400);

      final capped = tieCapacity(asMm2: 1000, fyNPerMm2: 500);
      final atCap = tieCapacity(asMm2: 1000, fyNPerMm2: 420);
      expect(capped, closeTo(atCap, 1e-9));
    });

    test('a caller that read a different ceiling can set it', () {
      expect(
        tieCapacity(asMm2: 1000, fyNPerMm2: 500, fyCapNPerMm2: 500),
        closeTo(500000 / 1.15, 1e-6),
      );
    });
  });

  group('the angle rule of 6-11-3-2-2-هـ, p.6-108', () {
    Check angleCheck(double? angle) => designStrutAndTie(
      StrutAndTieInput(
        fcuNPerMm2: 35,
        shape: StrutShape.prismatic,
        strutAreaMm2: 50000,
        nodeType: NodeType.ccc,
        nodeAreaMm2: 40000,
        strutAngleDeg: angle,
      ),
    ).checks.last;

    test('26 degrees passes', () {
      final row = angleCheck(26);
      expect(row.verdict, CheckVerdict.pass);
      expect(row.limit, 26);
      expect(row.source.page, '6-108');
    });

    test('25.9 degrees fails', () {
      expect(angleCheck(25.9).verdict, CheckVerdict.fail);
    });

    test('a steeper strut passes', () {
      expect(angleCheck(45).verdict, CheckVerdict.pass);
    });

    test('no angle given is not computed, not a pass', () {
      final row = angleCheck(null);
      expect(row.verdict, CheckVerdict.notComputed);
      expect(row.value, isNull);
    });
  });

  group('the design and its four rows', () {
    StrutAndTieResult run({
      double? strutDemand = 500000,
      double? tieDemand = 300000,
      double? nodeDemand = 400000,
    }) => designStrutAndTie(
      StrutAndTieInput(
        fcuNPerMm2: 35,
        shape: StrutShape.prismatic,
        strutAreaMm2: 50000,
        nodeType: NodeType.ccc,
        nodeAreaMm2: 40000,
        fyNPerMm2: 420,
        tieSteelMm2: 1000,
        strutAngleDeg: 40,
        strutDemandN: strutDemand,
        tieDemandN: tieDemand,
        nodeDemandN: nodeDemand,
      ),
    );

    test('every row inside its limit is a pass', () {
      final r = run();
      expect(r.checks.length, 4);
      expect(r.pass, isTrue);
      expect(r.checks.map((c) => c.verdict),
          everyElement(CheckVerdict.pass));
    });

    test('the capacities are the three the clause prints', () {
      final r = run();
      expect(r.fcdStrut, closeTo(14.65625, 1e-9));
      expect(r.fcdNode, closeTo(14.65625, 1e-9));
      expect(r.strutCapacityN, closeTo(14.65625 * 50000, 1e-6));
      expect(r.tieCapacityN, closeTo(420000 / 1.15, 1e-6));
      expect(r.nodeCapacityN, closeTo(14.65625 * 40000, 1e-6));
    });

    test('a demand over its capacity fails, and only that row', () {
      final r = run(tieDemand: 400000);
      expect(r.checks[1].verdict, CheckVerdict.fail);
      expect(r.checks[0].verdict, CheckVerdict.pass);
      expect(r.checks[2].verdict, CheckVerdict.pass);
      expect(r.pass, isFalse);
    });

    test('a demand equal to the capacity passes', () {
      final r = run(strutDemand: 14.65625 * 50000);
      expect(r.checks[0].verdict, CheckVerdict.pass);
      expect(r.checks[0].ratio, closeTo(1.0, 1e-12));
    });

    test('a missing demand is not computed, and not a zero', () {
      final r = run(tieDemand: null);
      expect(r.checks[1].verdict, CheckVerdict.notComputed);
      expect(r.checks[1].value, isNull);
      // and an unproven row does not turn the design into a failure
      expect(r.pass, isTrue);
    });

    test('every row cites the clause and the page it was read on', () {
      final r = run();
      expect(r.checks[0].source, const SourceRef.code('6-11-3-2-2', page: '6-107'));
      expect(r.checks[1].source, const SourceRef.code('6-11-3-3', page: '6-108'));
      expect(r.checks[2].source, const SourceRef.code('6-11-3-4-2', page: '6-110'));
      expect(r.checks[3].source, const SourceRef.code('6-11-3-2-2-هـ', page: '6-108'));
      for (final row in r.checks) {
        expect(row.source.isPrintedCode, isTrue);
      }
    });

    test('the strut with longitudinal steel says which equation it used', () {
      final r = designStrutAndTie(
        StrutAndTieInput(
          fcuNPerMm2: 35,
          shape: StrutShape.prismatic,
          strutAreaMm2: 50000,
          nodeType: NodeType.ccc,
          nodeAreaMm2: 40000,
          strutLongitudinalSteelMm2: 800,
          fyNPerMm2: 420,
          strutAngleDeg: 40,
        ),
      );
      expect(r.checks[0].noteEn, contains('6-70'));
      expect(
        r.strutCapacityN,
        closeTo(14.65625 * 50000 + 800 * 420 / 1.3, 1e-6),
      );
    });

    test('the 0.70 strut is the one that asks for transverse steel', () {
      expect(StrutShape.bottleParallelToCracks.needsTransverseSteel, isTrue);
      expect(StrutShape.bottleInclinedToCracks.needsTransverseSteel, isFalse);
      expect(StrutShape.prismatic.needsTransverseSteel, isFalse);
    });
  });
}
