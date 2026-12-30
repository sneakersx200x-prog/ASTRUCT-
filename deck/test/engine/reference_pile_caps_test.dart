// The reference building has a pile decision and a cap under every column.
//
// Until 29 Dec 2026 it had none: the design refused and named two inputs it did
// not have - the boreholes (pile_cap_from_model.dart:134) and the nominal
// maximum aggregate size (pile_cap_engine.dart:135). The module was not
// missing; the ground was. This test is the proof of that sentence, and it is
// the reason S-04 has something to draw.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every column in the reference building has a pile and a cap', () {
    final Project p = Project(name: 'ref');
    writeReferenceValues(p);
    const ColumnsConfig config = ColumnsConfig(
    brace: BraceState.unbraced,
      fcu: 30,
      fy: 400,
      coverMm: 75,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final BuildingModel model = referenceBuilding(p);
    final PileCapsFromModel out = pileCapsFromColumns(
      workbookReferenceDesign(config),
      config: pileDesignConfigOf(p),
      model: model,
    );

    expect(out.missing, isEmpty);
    expect(out.refused, isEmpty);
    expect(out.refusal, isNull);
    expect(out.caps.length, 12);

    expect(out.decision, isNotNull);
    expect(out.decision!.diameterMm, 600);
    expect(out.decision!.capacityKN, closeTo(746.9, 0.5));

    for (final PileCapAtColumn c in out.caps) {
      expect(c.count, greaterThanOrEqualTo(1), reason: c.column);
      expect(c.lengthMm, greaterThan(0), reason: c.column);
      expect(c.widthMm, greaterThan(0), reason: c.column);
      expect(c.thicknessMm, greaterThan(0), reason: c.column);
    }
    // Ten caps close and two are over, on the column's own node: C9 and C16
    // carry 500 mm columns, and A_cn f_cd at beta_n 0.8 (cl 6-11-4-2 on printed
    // p.6-110) is less than the load those columns hand down. The cap cannot
    // answer it - the column is what needs re-designing - so the test states it
    // rather than calling the section sound.
    final List<PileCapAtColumn> failing =
        out.caps.where((PileCapAtColumn c) => c.fails).toList();
    expect(failing.map((PileCapAtColumn c) => c.column).toList()..sort(),
        <String>['C16', 'C9']);
    for (final PileCapAtColumn c in failing) {
      expect(
        <String>[
          for (final CapCheck k in c.result!.checks)
            if (k.verdict == CapVerdict.overLimit) k.name,
        ],
        <String>['NODE AT COLUMN'],
        reason: '${c.column} fails on a row other than the column node',
      );
    }
    expect(out.caps.where((PileCapAtColumn c) => c.closes).length, 10);
    final PileCapAtColumn one =
        out.caps.firstWhere((PileCapAtColumn c) => c.count == 1);
    final PileCapAtColumn two =
        out.caps.firstWhere((PileCapAtColumn c) => c.count == 2);
    expect(one.lengthMm, closeTo(740, 1));
    expect(one.widthMm, closeTo(740, 1));
    expect(two.lengthMm, closeTo(2540, 1));
  });
}
