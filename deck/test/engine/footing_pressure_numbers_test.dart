// The bearing pressure, pinned as a number for each project by name.
//
// `bearing_single_source_test.dart` holds the RELATION: utilisation x q_allow
// = the gross pressure, so a project designed on the wrong allowable cannot
// pass. That guard stayed green on 29 Dec 2026 while the pressure itself moved
// from 343 to 349 kN/m2 in a screenshot, because a relation is satisfied by
// every pair of numbers that keeps it. A guard on the relation does not see a
// number move, and a guard on the number does not see a relation break. Both
// are needed, and this is the second one.
//
// Each project is named above its own numbers: a number without the name of the
// project it came from is the same defect one level up.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_from_columns.dart';
import 'package:astruct/engine/design/model/footings_for_3d.dart' as three_d;
import 'package:astruct/engine/input/project/project.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the reference building presses the soil on the numbers it was designed '
      'on: 5 floors, 12 columns, the fixture writeReferenceValues builds', () {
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
    final FootingsFromColumns out =
        footingsFromColumns(workbookReferenceDesign(config));
    final FootingsConfig fc = three_d.footingsConfigOf(p);
    final FootingsDesign pads = FootingsDesign(fc, out.inputs);

    expect(pads.results.length, 12);
    expect(fc.qAllow, 250);
    // The service ratio is the loads' own: 12.853 / 8.895.
    expect(fc.serviceRatio, closeTo(1.4449690837549183, 1e-12));

    // code: (gross pressure kN/m2, utilisation)
    const Map<String, (double, double)> pinned = <String, (double, double)>{
      'C1': (231.8, 0.927),
      'C2': (248.7, 0.995),
      'C3': (231.8, 0.927),
      'C8': (245.1, 0.980),
      'C9': (243.9, 0.976),
      'C10': (245.1, 0.980),
      'C15': (245.1, 0.980),
      'C16': (243.9, 0.976),
      'C17': (245.1, 0.980),
      'C22': (231.8, 0.927),
      'C23': (248.7, 0.995),
      'C24': (231.8, 0.927),
    };
    for (final FootingResult r in pads.results) {
      final (double, double)? want = pinned[r.code];
      expect(want, isNotNull, reason: '${r.code} is not in the pinned set');
      expect(r.maxGrossPressure, closeTo(want!.$1, 0.05),
          reason: '${r.code} gross pressure');
      expect(r.utilisation, closeTo(want.$2, 0.0005),
          reason: '${r.code} utilisation');
      // And the relation still holds, on the pinned number.
      expect(r.utilisation! * 250, closeTo(r.maxGrossPressure!, 1e-9));
    }
  });
}
