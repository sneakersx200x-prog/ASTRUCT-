// 8-6-3-2, printed 130: L_x/L_y not more than 4.00, projections not more than
// 5 % of the storey area, e_o not more than 15 % of the dimension, and a
// diaphragm stiff enough not to change the load distribution.

import 'package:astruct/seismic_engine.dart';
import 'package:flutter_test/flutter_test.dart';

StoreyPlanGeometry _plan({
  double lx = 20,
  double ly = 12,
  double area = 240,
  double? projection = 0,
  double? eox = 1.0,
  double? eoy = 1.0,
  bool? diaphragm = true,
  int storey = 1,
}) => StoreyPlanGeometry(
  lxM: lx,
  lyM: ly,
  storeyAreaM2: area,
  projectionAreaM2: projection,
  eccentricityXM: eox,
  eccentricityYM: eoy,
  diaphragmStiffEnough: diaphragm,
  storeyNumber: storey,
);

void main() {
  group('8-6-3-2 the plan criteria, printed 130', () {
    test('a 20 by 12 rectangle is regular on every computable criterion', () {
      final c = planRegularity(_plan());
      final verdict = regularityVerdict(c);
      expect(verdict, 'regular');
      // L_x/L_y = 20/12 = 1.667 against 4.00.
      expect(c.first.value, closeTo(1.6666667, 1e-6));
      expect(c.first.pass, isTrue);
      // e_o/L = 1.0/20 = 0.05 and 1.0/12 = 0.0833, the worse is 0.0833 < 0.15.
      final ecc = c.firstWhere((e) => e.name == 'اللامركزية e_o');
      expect(ecc.value, closeTo(1 / 12, 1e-9));
      expect(ecc.pass, isTrue);
    });

    test('a 20 by 4 plan is 5.0 against 4.00 and fails', () {
      final c = planRegularity(_plan(lx: 20, ly: 4, area: 80, eoy: 0.5));
      expect(c.first.value, closeTo(5.0, 1e-9));
      expect(c.first.pass, isFalse);
      expect(regularityVerdict(c), 'irregular');
    });

    test('projections of 6 % fail, 5 % pass', () {
      final six = planRegularity(_plan(projection: 14.4)); // 6 % of 240
      expect(six[1].value, closeTo(0.06, 1e-9));
      expect(six[1].pass, isFalse);
      final five = planRegularity(_plan(projection: 12.0)); // 5 %
      expect(five[1].pass, isTrue);
    });

    test('an eccentricity of 16 % of the dimension fails', () {
      final c = planRegularity(_plan(eox: 3.2)); // 3.2/20 = 0.16
      final ecc = c.firstWhere((e) => e.name == 'اللامركزية e_o');
      expect(ecc.value, closeTo(0.16, 1e-9));
      expect(ecc.pass, isFalse);
    });

    test('a criterion nobody can compute is unknown, not a pass', () {
      // No eccentricity: the centre of rigidity is not in the model.
      final c = planRegularity(_plan(eox: null, eoy: null));
      final ecc = c.firstWhere((e) => e.name == 'اللامركزية e_o');
      expect(ecc.value, isNull);
      expect(ecc.pass, isNull);
      expect(regularityVerdict(c), 'unknown');
    });

    test('an undeclared diaphragm is unknown too', () {
      final c = planRegularity(_plan(diaphragm: null));
      expect(regularityVerdict(c), 'unknown');
    });

    test('no criteria at all is unknown, never regular', () {
      expect(regularityVerdict(const []), 'unknown');
    });

    test('the run carries the criteria and the verdict when plans are given', () {
      final r = SeismicActions.run(
        SeismicInput(
          place: 'القاهرة',
          spectralType: SpectralType.type1,
          soil: SoilClass.c,
          importance: ImportanceGroup.iii,
          use: BuildingUse.residential,
          system: StructuralSystem.momentFrames,
          ductility: DuctilityLevel.limited,
          storeys: [
            for (var k = 0; k < 6; k++)
              const SeismicStorey(
                heightM: 3,
                deadKN: 1000,
                liveKN: 0,
                elasticDriftM: 0.0018,
              ),
          ],
          planLengthM: 20,
          planWidthM: 12,
          driftElements: DriftElementKind.ductile,
          regularInPlan: true,
          regularInElevation: true,
          frictionCoefficient: 0.5,
          requiredOverturningFactor: 1.5,
          requiredSlidingFactor: 1.5,
          storeyPlans: [_plan()],
        ),
      );
      final keys = r.checks.map((c) => c.key).toList();
      expect(keys, contains('regularity-L_x/L_y-1'));
      expect(keys, contains('regularity-اللامركزية e_o-1'));
      expect(r.notes.any((n) => n.contains('انتظام المسقط')), isTrue);
    });
  });
}
