// The fire tables live in one place, and this is the guard that keeps it so.
//
// The defect this holds: `CoverInputs` carried its own copy of the fire rows -
// the slab's five periods, three of the column's six, and one cell for the beam -
// and the beam's copy disagreed with the page at 2 h. Three copies of a table in
// the tree is three chances to be wrong, and only one of them is checked against
// the reference.
//
// The guard is behavioural on purpose: it asks every field at every period the
// page prints and compares the answer with `cover_tables`. A new local table
// answers differently on at least one cell, and this fails.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/covers/cover_tables.dart';

void main() {
  const List<double> periods = <double>[0.5, 1, 1.5, 2, 3, 4];

  test('the slab fire minimum is the table at every period the page prints', () {
    for (final double h in periods) {
      for (final AggregateType a in AggregateType.values) {
        for (final bool pre in <bool>[false, true]) {
          final CoverInputs i =
              CoverInputs(fireHours: h, aggregate: a, prestressed: pre);
          final double field =
              i.fields.firstWhere((CoverField f) => f.key == 'slab').fireMinimumMm;
          final String stone = a == AggregateType.siliceous
              ? 'ركام سيليسي'
              : 'ركام كربوناتي أو متوسط الوزن';
          final String kind = pre ? 'خرسانة سابقة الإجهاد' : 'خرسانة مسلحة';
          final CoverFromTable t = fireCoverFor(
            member: 'slab',
            hours: h,
            condition: '$stone - $kind',
          );
          expect(field, t.mm ?? 0,
              reason: 'slab at $h h, $stone, $kind');
        }
      }
    }
  });

  test('the column fire minimum is the table at every period the page prints',
      () {
    for (final double h in periods) {
      final CoverInputs i = CoverInputs(fireHours: h);
      final double field =
          i.fields.firstWhere((CoverField f) => f.key == 'column').fireMinimumMm;
      final CoverFromTable t = fireCoverFor(
        member: 'column',
        hours: h,
        condition: 'كل أنواع الركام',
      );
      expect(field, t.mm ?? 0, reason: 'column at $h h');
    }
  });

  test('the beam fire minimum is the table at every period and width band', () {
    for (final double h in periods) {
      for (final double w in <double>[120, 150, 200, 300]) {
        for (final bool c in <bool>[true, false]) {
          final CoverInputs i =
              CoverInputs(fireHours: h, beamWidthMm: w, beamContinuous: c);
          final double field =
              i.fields.firstWhere((CoverField f) => f.key == 'beam').fireMinimumMm;
          final CoverFromTable t =
              beamFireCover(hours: h, widthMm: w, continuous: c);
          expect(field, t.mm ?? 0, reason: 'beam $w mm, continuous $c, at $h h');
        }
      }
    }
  });
}
