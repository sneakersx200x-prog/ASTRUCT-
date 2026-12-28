// Every number in the material tables says where it came from.
//
// The file's header says the table was read from `جداول Tables`, and that was
// true of the file and false of every row: the row's own number lived in a
// comment beside it, written by hand, tied to nothing, and printed nowhere. A
// number whose source cannot be read by a screen is a number a reader assumes
// came from the code.
//
// So the source is a field now, and this refuses a row without one. It also
// holds the one row where the workbook and the code disagree: the sheet's
// external-wall brick is 18 kN/m3 and ECP 201 p.19 puts hollow clay at 12-15.
// The number stays the sheet's - the app reports the file the engineer works
// from, it does not overrule it - and the disagreement has to be carried in the
// row, in words, so it reaches the screen instead of being settled in silence.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/materials/material_tables.dart';

void main() {
  test('every mortar mix names the sheet row it came from', () {
    expect(MortarMix.all, isNotEmpty);
    for (final MortarMix m in MortarMix.all) {
      expect(m.source.fromSheet, isTrue, reason: 'mortar ${m.id} has no sheet row');
      expect(m.source.sheetRow, isNotNull);
      expect(m.source.label, contains('${m.source.sheetRow}'));
    }
  });

  test('every brick names the sheet row it came from', () {
    expect(BrickType.all.length, 6);
    for (final BrickType b in BrickType.all) {
      expect(b.source.fromSheet, isTrue, reason: 'brick ${b.id} has no sheet row');
      expect(b.source.sheetRow, isNotNull);
    }
  });

  test('no two rows claim the same sheet row', () {
    final rows = <int>[
      for (final MortarMix m in MortarMix.all) m.source.sheetRow!,
      for (final BrickType b in BrickType.all) b.source.sheetRow!,
    ];
    expect(rows.toSet().length, rows.length,
        reason: 'two rows read the same sheet line; one of the numbers is attributed wrong');
  });

  test('the three loose constants name their cell', () {
    for (final MaterialSource s in <MaterialSource>[
      cementBagSource,
      brickWasteSource,
      concreteWasteSource,
    ]) {
      expect(s.fromSheet, isTrue);
      expect(s.sheetRow, isNotNull);
    }
  });

  test('the brick the code disagrees with says so, in the row', () {
    final BrickType brick = BrickType.byId('red_25x12x6')!;

    // The workbook's number, unchanged: the app does not overrule the file.
    expect(brick.densityKnM3, 18);
    expect(brick.source.sheetRow, 146);

    // And the disagreement travels with it. A row that prints 18 with no word
    // about the code reads as a number the code agrees with, and it is not.
    final String? conflict = brick.source.conflictsWith;
    expect(conflict, isNotNull,
        reason: 'the 18 is the sheet\'s and ECP 201 p.19 gives 12-15 for hollow clay; '
            'removing the note leaves the number looking like the code\'s');
    expect(conflict, contains('ECP 201'));
    expect(conflict, contains('12-15'));

    // No other row claims a conflict it does not have.
    for (final BrickType b in BrickType.all) {
      if (b.id == 'red_25x12x6') continue;
      expect(b.source.conflictsWith, isNull,
          reason: '${b.id} carries a conflict note nobody measured');
    }
  });
}
