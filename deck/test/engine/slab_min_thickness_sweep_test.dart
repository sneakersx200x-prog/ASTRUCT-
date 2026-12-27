// The minimum-thickness table, swept: 2 to 12 m, three continuity cases, one-
// and two-way, static and dynamic. 132 rows, printed so the old engine's rows
// can be diffed against these.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';

void main() {
  test('sweep the minimum thickness', () {
    for (double span = 2000; span <= 12000; span += 1000) {
      for (final int cont in <int>[0, 1, 2]) {
        for (final bool two in <bool>[false, true]) {
          for (final bool dyn in <bool>[false, true]) {
            final m = slabMinThickness(
              spanMm: span,
              continuity: cont,
              twoWay: two,
              dynamicLoads: dyn,
            );
            // ignore: avoid_print
            print('SW $span $cont $two $dyn ${m.requiredMm.toStringAsFixed(2)} ${m.ratioMm.toStringAsFixed(2)} ${m.absoluteMm}');
          }
        }
      }
    }
  });
}
