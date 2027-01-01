// The single-panel slab plate has its own number in the register.
//
// The slab plan is S-09 and stays S-09. A plate of one panel is a second
// drawing, and `PlateRegister.refusalFor` refuses any number the register does
// not hold - so a plate that borrowed S-09 either duplicated it or was refused,
// and the screen that wires the plates stopped on one of the two.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('S-09b is in the register and S-09 is unchanged', () {
    final PlateEntry? single = PlateRegister.byNumber('S-09B');
    expect(single, isNotNull);
    expect(single!.title, isNotEmpty);
    expect(single.measuredPaper, isNotEmpty);
    expect(single.measuredScale, isNotEmpty);
    final PlateEntry? plan = PlateRegister.byNumber('S-09');
    expect(plan, isNotNull);
    expect(plan!.title, 'Slab plan');
  });

  test('no two plates carry the same number', () {
    final List<String> numbers = <String>[
      for (final PlateEntry e in PlateRegister.plates) e.number,
    ];
    expect(numbers.toSet().length, numbers.length,
        reason: 'a repeated number is two plates a reader cannot tell apart');
  });

  test('a number the register does not hold is refused, and S-09b is not', () {
    expect(PlateRegister.refusalFor('S-99'), isNotNull);
    expect(PlateRegister.refusalFor('S-09B'), isNull);
    // The refusal is what the plate bridge returns, not only what the register
    // says: a bridge that composes an unregistered number prints a sheet no
    // index can point at.
    final BridgeResult unknown = const PlateBridge().slabPlate(
        project: referenceProject().name,
      row: const SlabRow(
        mark: 'S1',
        shortSpanMm: 5000,
        longSpanMm: 6000,
        thicknessMm: 180,
        coverMm: 25,
        bars: <SlabBarLine>[
          SlabBarLine(
              mark: '1', diameterMm: 12, spacingMm: 150, direction: 'x', role: 'bottom main'),
        ],
      ),
      sheetNo: 'S-99',
    );
    expect(unknown.ok, isFalse);
    expect(unknown.refusals.single, contains('S-99'));
    final BridgeResult held = const PlateBridge().slabPlate(
        project: referenceProject().name,
      row: const SlabRow(
        mark: 'S1',
        shortSpanMm: 5000,
        longSpanMm: 6000,
        thicknessMm: 180,
        coverMm: 25,
        bars: <SlabBarLine>[
          SlabBarLine(
              mark: '1', diameterMm: 12, spacingMm: 150, direction: 'x', role: 'bottom main'),
        ],
      ),
      sheetNo: 'S-09B',
    );
    expect(held.ok, isTrue, reason: held.refusals.join('\n'));
    expect(held.plates.single.block.sheetNo, 'S-09B');
  });
}
