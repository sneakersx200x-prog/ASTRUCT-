import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/design/dashboard_quantities.dart';
import 'package:astruct/bar_schedule.dart';
import 'package:astruct/materials/steel_quantity.dart';

ElementSchedule _schedule(String kind, double kg, {int count = 1}) =>
    ElementSchedule(
      code: '$kind-1',
      kind: kind,
      basis: 'test',
      rows: [
        BarScheduleRow(
          mark: '1',
          role: 'main',
          diameterMm: 16,
          cutMm: 1000,
          count: 1,
          shape: ScheduleShape.straight,
          rule: 'test',
        ),
      ],
      elements: count,
    );

void main() {
  test('the total is the parts, and the footings are a part beside them', () {
    // The schedule's own rows decide kg; this only needs the shape of the sum.
    final q = dashboardQuantities(
      elements: [_schedule('Column', 1), _schedule('Beam', 1)],
      footings: const [],
    );
    var parts = 0.0;
    for (final v in q.steelByElement.values) {
      parts += v;
    }
    // The invariant the card was missing: a total that is not the parts beside
    // it is a total the man prices work off and cannot check.
    expect(q.steelKg, closeTo(parts, 1e-9));
    expect(q.steelByElement.keys, containsAll(['Column', 'Beam']));
  });

  test('an element with no concrete figure is named, not dropped', () {
    final q = dashboardQuantities(
      elements: [_schedule('Column', 1), _schedule('Slab', 1)],
      footings: const [],
    );
    expect(q.concreteByElement, isEmpty);
    expect(q.uncomputed, containsAll(['Column', 'Slab']));
  });

  test("the bill's laps, anchored ends and waste join the card's steel", () {
    // The card prices what it prints. The element rows are the designed bars;
    // the laps, the anchored ends and the waste are steel the site buys and the
    // rows do not carry, so a card built on the rows alone tells a man to buy
    // less than the job needs. When a bill is passed, its parts are parts of the
    // card, and the total is still their sum.
    final schedule = ElementSchedule(
      code: 'C1',
      kind: 'Column',
      basis: 'test',
      rows: [
        BarScheduleRow(
          mark: 'C1-M',
          role: 'main',
          diameterMm: 16,
          cutMm: 3000,
          count: 8,
          shape: ScheduleShape.straight,
          rule: 'test',
          laps: 1,
          anchorages: 2,
        ),
      ],
    );
    final bill = SteelQuantity.of(
      schedules: [schedule],
      ldMm: 828,
      lapMm: 1040,
      wastePercent: 8,
    );
    final q = dashboardQuantities(
      elements: [schedule],
      footings: const [],
      bill: bill,
    );
    expect(
      q.steelByElement.keys,
      containsAll(['Laps', 'Anchorage', 'Waste 8%']),
    );
    expect(q.steelKg, closeTo(bill.computedKg, 1e-9));
    var parts = 0.0;
    for (final v in q.steelByElement.values) {
      parts += v;
    }
    expect(q.steelKg, closeTo(parts, 1e-9));
    expect(q.steelKg, greaterThan(bill.designedKg!));
  });
}
