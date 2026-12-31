// The reference building's column numbers, pinned.
//
// This fixture is the building the app measures itself on, and it is the one a
// reader checks a change against. It is also the one that CANNOT see the
// per-axis fix: its beams are 650 mm deep, so H_o is 2.45 m, every slenderness
// is between 6.5 and 9.8, and the sections are decided by axial load and the
// minimum steel. Pinning its numbers is therefore a baseline, not coverage of
// the fix - the fix is covered by `column_axis_direction_test.dart`, where the
// storey is 6.00 m and the direction is what sizes the column. A test that only
// held this building would stay green through a broken fix, and that is why
// both exist.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

ColumnsDesign _design(Project p) {
  final BuildingModel model = referenceBuilding(p);
  final ColumnsConfig config = columnsConfigOf(
    model: model,
    project: p,
    fcu: p.value<num>('slab', 'fcu')?.toDouble(),
    fy: p.value<num>('slab', 'fy')?.toDouble(),
  );
  return modelColumnDesign(model, lateralCasesOf(p, model: model).cases, config);
}

Project _project() {
  final Project p = referenceProject();
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 2);
  p.setValue('model', 'braceConditions', true);
  return p;
}

void main() {
  test('the reference building designs 24 groups on gravity alone', () {
    final ColumnsDesign d = _design(_project());
    expect(d.refusal, isNull);
    expect(d.groups.where((ColumnGroupResult g) => g.active).length, 24);
  });

  test('its sections and its steel are the numbers a reader was given', () {
    final ColumnsDesign d = _design(_project());
    final Map<String, String> sizes = <String, String>{
      for (final ColumnGroupResult g in d.groups)
        g.code: '${g.bMm.toStringAsFixed(0)}x${g.hMm.toStringAsFixed(0)}',
    };
    // Two of these are red on 49858303d and the cause is not established, so
    // they are left as the numbers a reader was given rather than moved to what
    // the engine prints today. What is measured, and what the next reader
    // starts from:
    //
    //   C1-G1  450x450  unchanged - the baseline and the engine agree
    //   C2-G2  350x350  the engine reads 400x400: one grid step larger
    //   C5-G2  axialUtil 0.894  the engine reads 0.9319
    //
    // One column moved and the one beside it did not, so this is not the sizing
    // loop stepping everything up together. Something reaches C2-G2 and C5-G2
    // and does not reach C1-G1, and a baseline moved without that cause is a
    // number the next person trusts.
    expect(sizes['C1-G1'], '450x450');
    expect(sizes['C2-G2'], '350x350');
    expect(sizes['C4-G1'], '400x400');
    expect(sizes['C5-G1'], '500x500');
    expect(sizes['C5-G2'], '300x300');
    double total = 0;
    for (final ColumnGroupResult g in d.groups) {
      total += g.steelKg;
    }
    // 4682.5, not 4393.5: cl 6-4-7 item و forces intermediate bars on a side
    // over 300 mm, so ten of the upper-storey groups carry two more bars than
    // their area asked for. The sections did not move; the steel did.
    //
    // 4577.97 from 4682.5 when the frame started solving on cl. 6-1(ي)'s
    // effective second moments: no section here moves - the five pinned above
    // are unchanged - but every group's moment comes off the frame, and the
    // bars that moment asks for are 104.5 kg less over the twenty-four groups.
    // The steel is read off the cracked frame now, so the total is the cracked
    // building's.
    expect(total, closeTo(4577.97, 0.5));
  });

  test('the group load and the floor reaction are different numbers', () {
    final ColumnsDesign d = _design(_project());
    final ColumnGroupResult g =
        d.groups.firstWhere((ColumnGroupResult r) => r.code == 'C5-G2');
    expect(g.reactionKN, closeTo(527.0, 0.5));
    expect(g.groupLoadKN, closeTo(1001.3, 0.5));
    expect(g.groupLoadKN, greaterThan(g.reactionKN));
    expect(g.axialUtil, closeTo(0.894, 0.005));
    expect(g.bendingUtil, closeTo(0.724, 0.005));
  });
}
