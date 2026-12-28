// The formwork table is the drawing's own numbers multiplied out.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a side area is the length times the depth above the slab', () {
    const beams = <FormworkBeam>[
      FormworkBeam(mark: 'B1', lengthMm: 12000, widthMm: 300, depthMm: 600),
    ];
    final rows = formworkRowsFrom(
      beams: beams,
      slabThicknessMm: 160,
      floorLevelM: 3.0,
    );
    final r = rows.single;
    // Two sides, 12 m long, 440 mm deep above a 160 mm slab.
    expect(r.sideAreaM2, closeTo(2 * 12 * 0.44, 1e-9));
    expect(r.soffitAreaM2, closeTo(12 * 0.3, 1e-9));
    // The soffit sits a depth below the floor level.
    expect(r.soffitLevelM, '2.40');
    expect(r.sizeMm, '300x600');
  });

  test('a table built from the plan matches the plan\'s own beams', () {
    const plan = GeneralPlanInput(
      title: 'FORMWORK PLAN',
      xLines: <GridLine>[GridLine('1', 0), GridLine('2', 12000)],
      yLines: <GridLine>[GridLine('A', 0), GridLine('B', 6000)],
      beams: <PlanBeam>[
        PlanBeam(mark: 'B1', x0Mm: 0, y0Mm: 0, x1Mm: 12000, y1Mm: 0, widthMm: 300),
        PlanBeam(mark: 'B2', x0Mm: 0, y0Mm: 0, x1Mm: 0, y1Mm: 6000, widthMm: 250),
      ],
    );
    final beams = formworkBeamsFromPlan(
      plan,
      depthByMark: <String, double>{'B1': 600, 'B2': 500},
    );
    expect(beams.length, 2);
    expect(beams.first.lengthMm, closeTo(12000, 1e-9));
    expect(beams.last.lengthMm, closeTo(6000, 1e-9));

    final rows = formworkRowsFrom(
      beams: beams,
      slabThicknessMm: 160,
      floorLevelM: 3.0,
    );
    for (final r in rows) {
      // Nothing is typed: every number is the geometry's.
      final b = beams.firstWhere((x) => x.mark == r.mark);
      expect(r.sideAreaM2,
          closeTo(2 * (b.lengthMm / 1000) * ((b.depthMm - 160) / 1000), 1e-9));
      expect(r.soffitAreaM2,
          closeTo((b.lengthMm / 1000) * (b.widthMm / 1000), 1e-9));
    }
  });
}
