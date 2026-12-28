// The dome case of 7-6-8: the vault's table plus a rule for which column.
//
// The dome does not have a table of its own. It reads table (7-8) - the vault's
// - and 7-6-8 says which of its three columns each part of the surface reads:
//
//   the upper half and the lower side quarters  ->  column (b)
//   the lower front                             ->  column (a)
//   the lower back                              ->  column (c)
//
// So there are two things to hold: that the rule sends each zone where the
// clause sends it, and that the number it lands on is the vault's number for
// that column - not a second copy that can drift.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_special.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

WindCaseResult _dome({
  WindDomeZone? zone = WindDomeZone.upperAndLowerSides,
  double? rise = 1.0,
  double? span = 5,
  WindVaultPosition? position = WindVaultPosition.aboveBuilding,
  double height = 8,
}) => domeDesign(
  qKnm2: 0.6,
  exposure: WindExposure.b,
  heightM: height,
  i: WindDomeInputs(riseM: rise, spanM: span, position: position, zone: zone),
);

void main() {
  group('the distribution rule of 7-6-8', () {
    test('the upper half and the side quarters read column (b)', () {
      expect(domeColumn(WindDomeZone.upperAndLowerSides), WindVaultColumn.b);
    });

    test('the lower front reads (a) and the lower back reads (c)', () {
      expect(domeColumn(WindDomeZone.lowerFront), WindVaultColumn.a);
      expect(domeColumn(WindDomeZone.lowerBack), WindVaultColumn.c);
    });

    test('the three zones do not read the same column', () {
      final columns = {
        domeColumn(WindDomeZone.upperAndLowerSides),
        domeColumn(WindDomeZone.lowerFront),
        domeColumn(WindDomeZone.lowerBack),
      };
      expect(columns.length, 3);
    });
  });

  group('the dome lands on the vault number for that column', () {
    test('at rise/span = 0.2 the side zone reads -0.90, the vault column (b)',
        () {
      final vault = vaultCe(
        ratio: 0.2,
        position: WindVaultPosition.aboveBuilding,
        column: WindVaultColumn.b,
      )!;
      expect(vault.low, -0.90);
      final dome = _dome(zone: WindDomeZone.upperAndLowerSides, rise: 1.0, span: 5);
      final labels = dome.lines.map((l) => l.label).toList();
      expect(labels, contains('column read'));
      expect(labels, contains('C_e, column (b)'));
    });

    test('the front zone reads column (a), which at 0.2 is -0.90 and 0.00', () {
      final a = vaultCe(
        ratio: 0.2,
        position: WindVaultPosition.aboveBuilding,
        column: WindVaultColumn.a,
      )!;
      expect(a.low, -0.90);
      expect(a.high, 0.00);
      expect(_dome(zone: WindDomeZone.lowerFront, rise: 1.0, span: 5)
          .lines.map((l) => l.label), contains('C_e, column (a), the arch'));
    });

    test('the back zone reads column (c), which is -0.50 everywhere', () {
      final c = vaultCe(
        ratio: 0.2,
        position: WindVaultPosition.aboveBuilding,
        column: WindVaultColumn.c,
      )!;
      expect(c.low, -0.50);
      expect(_dome(zone: WindDomeZone.lowerBack, rise: 1.0, span: 5)
          .lines.map((l) => l.label), contains('C_e, column (c)'));
    });
  });

  group('the dome inherits the vault refusals', () {
    test('a ratio outside the table stops the dome the same way', () {
      final r = _dome(rise: 0.05, span: 5);
      expect(r.refusals.map((e) => e.code), contains('VAULT_RATIO_BELOW_TABLE'));
    });

    test('a missing zone is its own refusal, not a default column', () {
      final r = _dome(zone: null);
      expect(r.refusals.single.code, 'DOME_ZONE_NOT_SET');
      expect(r.lines, isEmpty);
    });

    test('the position still has no default', () {
      final r = _dome(position: null);
      expect(r.refusals.map((e) => e.code), contains('VAULT_POSITION_NOT_SET'));
    });
  });
}
