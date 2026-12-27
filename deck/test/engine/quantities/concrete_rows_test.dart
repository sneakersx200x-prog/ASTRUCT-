// The concrete, member by member, added up by hand.
//
// The small model is 4 m x 5 m, two floors, a 150 mm slab, 400 mm columns and
// 250 mm beams, every line 400 mm deep:
//
//   slab   = 4 x 5 x 0.150 x 2                         = 6.000 m3, one panel
//   X beam = 0.250 x 0.250 x (4 - 0.4) x 2             = 0.450 m3 each
//   Y beam = 0.250 x 0.250 x (5 - 0.4) x 2             = 0.575 m3 each
//   beams  = 2 x 0.450 + 2 x 0.575                     = 2.050 m3
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/design/quantities/concrete_rows.dart';
import 'package:astruct/engine/design/quantities/member_inventory.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';

BuildingModel smallModel() => BuildingModel(
  xSpans: const <double>[4],
  ySpans: const <double>[5],
  floors: 2,
  slabThicknessM: 0.15,
  columnSideM: 0.4,
  beamWidthM: 0.25,
  // The section each line was designed to. A measure that had to guess it would
  // be measuring a building nobody designed.
  beamWidthMmPerLine: const <String, double>{
    'X1': 250,
    'X2': 250,
    'Y1': 250,
    'Y2': 250,
  },
);

void main() {
  group('the concrete, member by member', () {
    test('a slab row is one panel, and the rows are the slab', () {
      final model = smallModel();
      final rows = slabRows(model);
      expect(rows.length, 1);
      expect(rows.first.id, 'slab_S1');
      expect(rows.first.areaM2, closeTo(20.0, 1e-12));
      expect(rows.first.count, 2, reason: 'over two floors');
      // 4 x 5 x 0.150 x 2 = 6.000 m3
      expect(rows.first.volumeM3, closeTo(6.0, 1e-12));
      // The part is the sum of its rows, not a second measure of them.
      expect(rowsSum(rows), closeTo(slabPart(model).volumeM3!, 1e-12));
    });

    test('a beam row is one span, and the rows are the beams', () {
      final model = smallModel();
      final depths = <String, double>{'X1': 400, 'X2': 400, 'Y1': 400, 'Y2': 400};
      final rows = beamRows(model, depths);
      expect(rows.length, 4, reason: 'four lines, one span each');
      final x = rows.where((r) => r.id.startsWith('beam_X'));
      final y = rows.where((r) => r.id.startsWith('beam_Y'));
      for (final r in x) {
        // Clear length between column faces: 4 - 0.4 = 3.6 m.
        expect(r.lengthM, closeTo(3.6, 1e-12));
        expect(r.volumeM3, closeTo(0.25 * 0.25 * 3.6 * 2, 1e-12));
      }
      for (final r in y) {
        expect(r.lengthM, closeTo(4.6, 1e-12));
        expect(r.volumeM3, closeTo(0.25 * 0.25 * 4.6 * 2, 1e-12));
      }
      expect(rowsSum(rows), closeTo(2.05, 1e-12));
      expect(
        rowsSum(rows),
        closeTo(beamPart(model, depths).volumeM3!, 1e-12),
        reason: 'the bill line is these rows added up',
      );
      // The row says its own section, so it can be checked on the drawing.
      expect(rows.first.section, '250 × 400 mm');
    });

    test('a line the design did not size has no row, and no beam is claimed',
        () {
      final model = smallModel();
      final rows = beamRows(model, <String, double>{'X1': 400});
      expect(rows.length, 1);
      expect(beamPart(model, <String, double>{'X1': 400}).volumeM3, isNull);
    });

    test('a column row is one group, at the number its design holds', () {
      final model = smallModel();
      final columns = modelColumnDesign(
        model,
        ColumnsConfig(fcu: 30, fy: 400, nFloors: model.floors),
      );
      final rows = columnRows(columns);
      expect(rows.length, columns.groups.length);
      expect(rowsSum(rows), closeTo(columns.concreteM3, 1e-9));
      for (final r in rows) {
        final g = columns.groups.firstWhere((g) => 'column_${g.code}' == r.id);
        expect(r.volumeM3, closeTo(g.concreteM3, 1e-12));
        expect(r.lengthM, closeTo(g.groupHeightM, 1e-12));
      }
    });

    test('the two measures of the concrete, and the whole difference named', () {
      final model = smallModel();
      final depths = <String, double>{
        'X1': 400,
        'X2': 400,
        'Y1': 400,
        'Y2': 400,
      };
      final below = beamPart(model, depths);
      expect(below.volumeM3, closeTo(2.05, 1e-12));
      // At their whole depth the same beams are 3.280 m3, and the whole
      // difference is the strip of slab inside them: 1.230 m3.
      final full = rowsSum(beamRows(model, depths, fullSection: true));
      expect(full, closeTo(3.28, 1e-12));
      expect(full - below.counted, closeTo(1.23, 1e-12));
      // The strip is the beams' width times the slab over their length: the
      // same 1.230 m3, measured the other way round, so the difference is not a
      // rounding artefact of the rows.
      expect(0.25 * 0.15 * (2 * 3.6 + 2 * 4.6) * 2, closeTo(1.23, 1e-12));
    });

    test('a line with no designed width is not measured on a default', () {
      // The same building with the widths taken away: no 250 stands in for
      // them, because a silent default is a number for a building that was
      // never designed.
      final bare = BuildingModel(
        xSpans: const <double>[4],
        ySpans: const <double>[5],
        floors: 2,
        slabThicknessM: 0.15,
        columnSideM: 0.4,
        beamWidthM: 0.25,
      );
      final depths = <String, double>{
        'X1': 400,
        'X2': 400,
        'Y1': 400,
        'Y2': 400,
      };
      expect(beamRows(bare, depths), isEmpty);
      final part = beamPart(bare, depths);
      expect(part.volumeM3, isNull, reason: 'missing, not a defaulted total');
      expect(part.missing, contains('4 of 4'));
      // And the same building with the widths carried in is measured.
      expect(beamPart(smallModel(), depths).volumeM3, closeTo(2.05, 1e-12));
    });

    test('the inventory names the three states, and the absent are absent', () {
      final model = smallModel();
      final columns = modelColumnDesign(
        model,
        ColumnsConfig(fcu: 30, fy: 400, nFloors: model.floors),
      );
      final concrete = ConcreteQuantities.of(
        model: model,
        columns: columns,
        footings: footingsForModel(
          model,
          config: const FootingsConfig(
            qAllow: 250,
            foundingDepth: 1.5,
            fcu: 30,
            fy: 400,
            serviceRatio: 1.44496908375492,
          ),
        ),
      );
      final inv = memberInventoryOf(concrete);
      // A member with a number is counted; one without is short; the members
      // the model has no element for are neither, and are named.
      expect(inv.counted.map((e) => e.id), contains('slabs'));
      expect(inv.counted.map((e) => e.id), contains('neck_columns'));
      expect(inv.short.map((e) => e.id), contains('pile_cap'));
      expect(inv.short.map((e) => e.id), contains('stairs'));
      for (final id in const <String>[
        'tie_beams',
        'parapet',
        'water_tank',
        'lift_shaft',
        'retaining_walls',
      ]) {
        expect(inv.notRepresented.map((e) => e.id), contains(id));
      }
      // Nothing the model cannot represent carries a number.
      for (final e in inv.notRepresented) {
        expect(e.amountM3, isNull);
        expect(e.reason, isNotNull);
      }
      // The summary is three numbers, not one.
      expect(inv.summary, contains('${inv.counted.length}'));
      expect(inv.summary, contains('${inv.notRepresented.length}'));
    });

    test('a row\'s printed dimensions multiply to its own volume', () {
      // The guard against a row that reads two different numbers: a footing
      // printed "2 x 2 x 450 mm" for a 2.25 x 2.25 x 0.45 pad. If the section
      // as printed does not produce the volume beside it, one of them is wrong
      // and the reader cannot tell which.
      final model = smallModel();
      final footings = footingsForModel(
        model,
        config: const FootingsConfig(
          qAllow: 250,
          foundingDepth: 1.5,
          fcu: 30,
          fy: 400,
          serviceRatio: 1.44496908375492,
        ),
      );
      final rows = footingRows(footings);
      expect(rows, isNotEmpty);
      for (final r in rows.where((r) => r.id.endsWith('_lean') == false)) {
        final parts = r.section
            .replaceAll('m', '')
            .split('×')
            .map((t) => double.parse(t.trim()))
            .toList();
        expect(parts.length, 3, reason: r.member);
        expect(
          parts[0] * parts[1] * parts[2],
          closeTo(r.volumeM3, 1e-6),
          reason: '${r.member}: ${r.section} does not make ${r.volumeM3}',
        );
      }
      for (final r in rows.where((r) => r.id.endsWith('_lean'))) {
        final parts = r.section
            .replaceAll('m', '')
            .split('×')
            .map((t) => double.parse(t.trim()))
            .toList();
        expect(parts[0] * parts[1] * parts[2], closeTo(r.volumeM3, 1e-6),
            reason: r.member);
      }
      // And a column: its section times its height.
      final columns = modelColumnDesign(
        model,
        ColumnsConfig(fcu: 30, fy: 400, nFloors: model.floors),
      );
      for (final r in columnRows(columns)) {
        final mm = r.section
            .replaceAll('mm', '')
            .split('×')
            .map((t) => double.parse(t.trim()) / 1000)
            .toList();
        expect(mm[0] * mm[1] * r.lengthM!, closeTo(r.volumeM3, 1e-6),
            reason: r.member);
      }
    });

    test('no cap designed means no cap row, not a row of zero', () {
      expect(pileCapRows(null), isEmpty);
    });
  });
}

// The two measures of the same concrete: the sheet's way counts the strip over
// every beam in the slab and again in the beam, the calculation counts it once.
//
//   slab            = 4 x 5 x 0.150 x 2          = 6.000 m3
//   beams below     = 2.050 m3 (added up above)
//   beams full      = 2 x 0.250 x 0.400 x 3.6 x 2 = 1.440
//                     2 x 0.250 x 0.400 x 4.6 x 2 = 1.840   -> 3.280 m3
//   the sheet's way = 6.000 - 2.050 + 3.280       = 7.230 m3
//   the difference  = 3.280 - 2.050               = 1.230 m3, all of it the
//                     strip of slab inside the beams

// The inventory: the building's members, and the model's account of them. The
// third state is the one a total cannot show on its own - a member the model
// has no element for is not a gap in the total, it is a member that is not
// there to be counted.
