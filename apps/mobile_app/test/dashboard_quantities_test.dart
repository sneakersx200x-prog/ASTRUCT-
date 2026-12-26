import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/design/dashboard_quantities.dart';
import 'package:astruct/bar_schedule.dart';
import 'package:astruct/footing_engine.dart';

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
}
