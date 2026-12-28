import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_register.dart';

import 'dxf_guard.dart';

// The numbering is one list. It grew out of the order the work was done in, and
// S-05 came to name both a pile cap detail and a column plan, while a note
// pointed at an S-04 that did not exist. A register read by the plates, by the
// cover and by the tests cannot drift from any of them.
void main() {
  test('no plate number is used twice', () {
    final seen = <String, int>{};
    for (final p in SheetRegister.plates) {
      seen[p.number] = (seen[p.number] ?? 0) + 1;
    }
    final twice = seen.entries.where((e) => e.value > 1).map((e) => e.key);
    expect(twice, isEmpty, reason: 'two plates answer to the same number');
  });

  test('every reference a note makes is a plate in the set', () {
    // The notes that name another sheet, as the plates carry them.
    const notes = [
      'Piles are not drawn on this sheet: the pile layout is S-04.',
      'The bar schedule is S-12.',
      'Foundation plan S-02, footing details S-03a and S-03b.',
    ];
    for (final note in notes) {
      for (final ref in SheetRegister.referencesIn(note)) {
        expect(SheetRegister.byNumber(ref), isNotNull,
            reason: '$ref is named on a sheet and is not in the set: a '
                'reference to a place that does not exist reads as if it were '
                'fine');
      }
    }
    // And the numbers a plate prints are the numbers of plates.
    for (final n in ['S-00', 'S-02', 'S-03b', 'S-05', 'S-12']) {
      expect(SheetRegister.byNumber(n), isNotNull, reason: '$n is missing');
    }
  });

  test('the cover is built from the register, not typed', () {
    final doc = SheetRegister.coverSheet(
      project: 'Building A',
      date: DateTime(2026, 12, 27),
    );
    final read = readDxf(doc.toDxf());
    for (final p in SheetRegister.plates) {
      expect(
        read.texts.any((t) => t.text.startsWith(p.number)),
        isTrue,
        reason: '${p.number} is in the register and not on the cover',
      );
    }
    // One row per plate, and nothing else with a number on it.
    final rows = read.texts.where((t) => t.text.trim().startsWith('S-')).toList();
    expect(rows.length, SheetRegister.plates.length);
    expect(SheetRegister.indexRows().length, SheetRegister.plates.length);
  });

  test('a plate that is not done says so on the index', () {
    final doc = SheetRegister.coverSheet(
      project: 'Building A',
      date: DateTime(2026, 12, 27),
    );
    final read = readDxf(doc.toDxf());
    for (final p in SheetRegister.plates.where((p) => p.state != PlateState.done)) {
      final row = read.texts.firstWhere((t) => t.text.startsWith(p.number));
      expect(row.text.contains('(لسه)') || row.text.contains('(ناقصة)'), isTrue,
          reason: '${p.number} is not done and the index does not say so: a '
              'sheet that reads as finished when it is not is worse than a '
              'missing one');
    }
  });
}
