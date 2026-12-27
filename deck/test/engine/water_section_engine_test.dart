// 4-3-2-7 against hand arithmetic from ص.4-73..4-75.
//
// The sheet's own example: f_cu 35 so f_ctr = 0.6 * sqrt(35) = 3.5496; t 850;
// f_ct(N) 0.1882, f_ct(M) 2.3256; t_v = 850 * (1 + 0.0809) = 918.8 mm, which is
// over 600, so eta = 1.40 and the limit is 3.5496 / 1.4 = 2.5354.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/water_section_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';

void main() {
  group('the eta table of (4-16), p.4-75', () {
    test('the four steps', () {
      expect(waterEtaFromTable(80), 1.00);
      expect(waterEtaFromTable(100), 1.00);
      expect(waterEtaFromTable(150), 1.20);
      expect(waterEtaFromTable(200), 1.20);
      expect(waterEtaFromTable(400), 1.30);
      expect(waterEtaFromTable(600), 1.40);
      expect(waterEtaFromTable(919), 1.40);
    });

    test('it is a table and not the tab\'s straight line below 200', () {
      // the tab's line 0.0005 t_v + 1.1 gives 1.15 at 100 mm; the table gives 1.00
      expect(waterEtaFromTable(100), isNot(closeTo(0.0005 * 100 + 1.1, 1e-9)));
    });
  });

  group('the effective thickness, Eq [4-89]', () {
    test('t_v = t (1 + f_ct(N)/f_ct(M))', () {
      expect(
        waterEffectiveThickness(
          tMm: 850,
          axialStressNPerMm2: 0.1882,
          bendingStressNPerMm2: 2.3256,
        ),
        closeTo(850 * (1 + 0.1882 / 2.3256), 1e-9),
      );
    });

    test('no moment takes the thinnest case instead of dividing by zero', () {
      expect(
        waterEffectiveThickness(
          tMm: 850,
          axialStressNPerMm2: 1.0,
          bendingStressNPerMm2: 0,
        ),
        100,
      );
    });
  });

  group('the demand and the limit, Eq [4-88]', () {
    test('the demand is the two stresses added', () {
      expect(
        waterTensileStress(
          axialStressNPerMm2: 0.1882,
          bendingStressNPerMm2: 2.3256,
        ),
        closeTo(2.5138, 1e-9),
      );
    });

    test('the limit is f_ctr over eta', () {
      expect(
        waterTensileLimit(fctrNPerMm2: 3.5496, tvMm: 919),
        closeTo(3.5496 / 1.4, 1e-9),
      );
    });
  });

  group('rho_min of 4-3-2-7-هـ', () {
    test('0.15 % thin, 0.30 % thick, linear between', () {
      expect(waterRhoMinPercent(150), 0.15);
      expect(waterRhoMinPercent(200), 0.15);
      expect(waterRhoMinPercent(400), closeTo(0.225, 1e-9));
      expect(waterRhoMinPercent(600), 0.30);
      expect(waterRhoMinPercent(900), 0.30);
    });
  });

  group('the two rows', () {
    List<Check> rows({double? provided}) => waterSectionChecks(
      fctrNPerMm2: 3.5496,
      axialStressNPerMm2: 0.1882,
      bendingStressNPerMm2: 2.3256,
      tMm: 850,
      providedSteelRatioPercent: provided,
    );

    test('the sheet\'s own example passes the tensile check', () {
      final r = rows(provided: 0.30);
      expect(r[0].verdict, CheckVerdict.pass);
      expect(r[0].value, closeTo(2.5138, 1e-9));
      expect(r[0].limit, closeTo(2.5354, 1e-3));
      expect(r[0].source.page, '4-74');
    });

    test('a stress over the limit fails', () {
      final r = waterSectionChecks(
        fctrNPerMm2: 3.0,
        axialStressNPerMm2: 0.5,
        bendingStressNPerMm2: 2.5,
        tMm: 850,
        providedSteelRatioPercent: 0.30,
      );
      expect(r[0].verdict, CheckVerdict.fail);
    });

    test('steel below rho_min fails, and none provided is not computed', () {
      expect(rows(provided: 0.20)[1].verdict, CheckVerdict.fail);
      expect(rows(provided: null)[1].verdict, CheckVerdict.notComputed);
      expect(rows(provided: null)[1].value, isNull);
    });
  });

  group('the card rows', () {
    List<WaterCardRow> card({double? provided = 0.30}) => waterSectionCard(
      fctrNPerMm2: 3.5496,
      axialStressNPerMm2: 0.1882,
      bendingStressNPerMm2: 2.3256,
      tMm: 850,
      providedSteelRatioPercent: provided,
    );

    test('eight rows, in reading order, each with a source', () {
      final rows = card();
      expect(rows.length, 8);
      for (final r in rows) {
        expect(r.labelKey, isNotEmpty);
      }
      expect(rows.first.labelKey, contains('f_ctr'));
      expect(rows[3].value, closeTo(918.8, 0.1)); // t_v
      expect(rows[4].value, 1.40); // eta over 600 mm
    });

    test('the two checks carry their verdicts, the numbers do not', () {
      final rows = card();
      expect(rows[5].verdict, CheckVerdict.pass);
      expect(rows[6].verdict, CheckVerdict.pass);
      expect(rows[0].verdict, isNull);
      expect(rows[3].verdict, isNull);
    });

    test('the classification row says the code is silent, and says why', () {
      final rows = card();
      final last = rows.last;
      expect(last.verdict, CheckVerdict.silent);
      expect(last.source.kind, SourceKind.office);
      expect(last.source.reference, contains('no tank or silo chapter'));
      expect(last.source.reference, contains('not'));
    });

    test('steel below rho_min fails that row', () {
      expect(card(provided: 0.20)[6].verdict, CheckVerdict.fail);
    });
  });
}
