// The reference building's heaviest column group, with its capacity computed by
// hand from the clause.
//
// The group is found by the load it carries, not by its name: C1-G1 is a corner.
// The number it is checked against is computed from the section the engine
// chose, by hand, from ECP 203 cl 4-2-1-3 p.4-11 Eq [4-12-a]:
//
//   P_u = 0.35 f_cu (A_c - A_s) + 0.67 f_y A_s
//
//   Section 500 x 500 mm, f_cu = 30 N/mm2, f_y = 400 N/mm2, 10 Ø16
//       A_s = 10 * pi * 16^2 / 4              = 2010.62 mm2
//       A_c = 500 * 500                        = 250000 mm2
//       0.35 * 30 * (250000 - 2010.62)         = 2603888 N = 2603.89 kN
//       0.67 * 400 * 2010.62                   =  538845 N =  538.85 kN
//       P_u                                    = 3142.73 kN
//
// This is the capacity of a section the engine chose, checked against the
// clause. It is not the engine's load model: the load takedown is the next
// number, and it is a different question.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

/// Computed by hand above, from Eq [4-12-a] p.4-11. Not a reading of the engine.
const double _handCapKn = 3142.73;

ColumnsDesign _design(Project p) {
  final BuildingModel m = modelFor3D(p)!;
  final ColumnsConfig c = columnsConfigOf(model: m, project: p, fcu: 30, fy: 400);
  return modelColumnDesignSettled(m, lateralCasesOf(p, model: m).cases, c);
}

void main() {
  test('the building has the columns the grid has, two of them interior', () {
    final ColumnsDesign d = _design(referenceProject(name: 'ref'));
    // A column carries one group per storey band, so the codes come as C5-G1
    // and C5-G2: the column is the part before the band.
    final Set<String> codes = <String>{
      for (final ColumnGroupResult g in d.groups) g.code.split('-G').first,
    };
    // 4 lines across 3 bays of 5 m, 3 lines across 2 bays of 6 m.
    expect(codes, hasLength(12), reason: 'codes: ${codes.toList()..sort()}');
    final Set<String> interior = <String>{
      for (final ColumnGroupResult g in d.groups)
        if (g.type == ColumnType.interior) g.code.split('-G').first,
    };
    expect(
      interior,
      hasLength(2),
      reason: 'an interior column takes a bay on every side, and this grid has '
          'one interior crossing: ${interior.toList()..sort()}',
    );
  });

  test('the heaviest group is checked against Eq [4-12-a] p.4-11 by hand', () {
    final ColumnsDesign d = _design(referenceProject(name: 'ref'));
    final ColumnGroupResult heaviest = d.groups.reduce(
      (ColumnGroupResult a, ColumnGroupResult b) =>
          a.puKN >= b.puKN ? a : b,
    );
    expect(
      heaviest.type,
      ColumnType.interior,
      reason: 'the heaviest column in a regular grid is an interior one; '
          'this one is ${heaviest.code} (${heaviest.type.name})',
    );
    // The section the hand calculation above is written for. If the engine
    // changes the section, the hand number changes with it and this test says
    // so by name instead of comparing two numbers that no longer belong
    // together.
    expect(
      <double>[heaviest.bMm, heaviest.hMm],
      <double>[500, 500],
      reason: '${heaviest.code}: the section moved to '
          '${heaviest.bMm.toStringAsFixed(0)}x${heaviest.hMm.toStringAsFixed(0)}; '
          'the hand number above is written for 500x500',
    );
    expect(
      heaviest.barCount,
      10,
      reason: '${heaviest.code}: ${heaviest.barCount} bars of '
          '${heaviest.barDiaMm.toStringAsFixed(0)} mm, the hand number is for 10',
    );
    expect(heaviest.barDiaMm, 16);

    final double diffKn = heaviest.pCapKN - _handCapKn;
    expect(
      diffKn.abs(),
      lessThan(0.05),
      reason: 'Eq [4-12-a] p.4-11, ${heaviest.code}, 500x500, 10Ø16, '
          'f_cu 30, f_y 400\n'
          '  engine  = ${heaviest.pCapKN.toStringAsFixed(2)} kN\n'
          '  by hand = ${_handCapKn.toStringAsFixed(2)} kN\n'
          '  diff    = ${diffKn.toStringAsFixed(2)} kN',
    );
  });
}
