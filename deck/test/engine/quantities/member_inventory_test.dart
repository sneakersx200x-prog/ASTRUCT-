// What the building has, and what the model has of it - three answers, not one.
//
// A member the model cannot hold is not a gap in a total: it is nothing at all,
// and a reader who is not told takes the bill for the building. So the list says
// counted, short, or not in this building, and the last one is the one a reader
// would otherwise go looking for.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/member_inventory.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/text/language.dart';
import '../../fixtures/cover_fixture.dart';

BuildingModel _model() => BuildingModel.forTests(
  xSpans: const <double>[4],
  ySpans: const <double>[5],
  floors: 2,
  slabThicknessM: 0.15,
  columnSideM: 0.4,
  beamWidthM: 0.25,
);

QuantityBoard _board({bool? pileCapInProject}) => QuantityBoard.of(
  model: _model(),
  columns: ColumnsDesign(const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, ), const <ColumnLocation>[]),
  footings: FootingsDesign(const FootingsConfig(), const <FootingInput>[]),
  schedule: const BarSchedule(rows: <ScheduleRow>[], note: ''),
  pileCapInProject: pileCapInProject,
);

void main() {
  setUp(() => currentLanguage = 'ar');

  test('a building with no cap is not short of a cap', () {
    final inv = _board(pileCapInProject: false).inventory;
    final cap = inv.entries.firstWhere((e) => e.id == 'pile_cap');
    expect(cap.state, MemberState.notInBuilding);
    expect(inv.short.map((e) => e.id), isNot(contains('pile_cap')),
        reason: 'a member the building does not have is not a gap');
    expect(inv.notInBuilding.map((e) => e.id), contains('pile_cap'));
  });

  test('a project with a cap page and no cap is short, and says so', () {
    final inv = _board(pileCapInProject: true).inventory;
    final cap = inv.entries.firstWhere((e) => e.id == 'pile_cap');
    expect(cap.state, MemberState.short);
    expect(cap.reason, isNotNull);
  });

  test('the roof is one floor of the slab measure, not a second volume', () {
    final inv = _board().inventory;
    final roof = inv.entries.firstWhere((e) => e.id == 'roof_slab');
    expect(roof.state, MemberState.counted);
    // 4 x 5 x 0.150 x 2 floors = 6.000 m3, so one floor is 3.000.
    expect(roof.amountM3, closeTo(3.0, 1e-9));
  });

  test('the members the model cannot hold are named', () {
    final inv = _board().inventory;
    final absent = inv.notRepresented.map((e) => e.id).toSet();
    expect(absent, containsAll(<String>[
      'drops',
      'parapet',
      'water_tank',
      'lift_shaft',
      'retaining_walls',
    ]));
  });

  test('the summary counts four states, and the four add up', () {
    final inv = _board(pileCapInProject: false).inventory;
    expect(inv.counted.length + inv.short.length + inv.notInBuilding.length +
        inv.notRepresented.length, inv.entries.length);
    expect(inv.summary, contains('مش في المبنى'));
  });
}
