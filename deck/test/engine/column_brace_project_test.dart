// The bracing the project answers reaches the effective length: the same
// building reads 0.75 when both directions are braced and 1.20 when they are
// not, and a direction nobody answered is not read as either.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project({int? x, int? y, bool conditions = false}) {
  final Project p = Project(name: 'bracing');
  p.put(StorageKey.modelColumnEndCase, 1);
  if (x != null) p.put(StorageKey.modelColumnBraceX, x.toDouble());
  if (y != null) p.put(StorageKey.modelColumnBraceY, y.toDouble());
  if (conditions) p.put(StorageKey.modelBraceConditions, true);
  return p;
}

void main() {
  test('braced in both directions reads 0.75; unbraced reads 1.20', () {
    final ColumnsConfig braced = columnsConfigOf(
      project: _project(x: 1, y: 1, conditions: true),
      fcu: 30,
      fy: 420,
    );
    expect(braced.braceResolved, BraceState.braced);
    expect(braced.effectiveLength.ratio, 0.75);
    expect(braced.braceNoteKey, isNull);

    final ColumnsConfig unbraced = columnsConfigOf(
      project: _project(x: 2, y: 2),
      fcu: 30,
      fy: 420,
    );
    expect(unbraced.braceResolved, BraceState.unbraced);
    expect(unbraced.effectiveLength.ratio, 1.20);
  });

  test('a direction nobody answered is not read as unbraced', () {
    final ColumnsConfig c = columnsConfigOf(
      project: _project(x: 2),
      fcu: 30,
      fy: 420,
    );
    expect(c.braceResolved, BraceState.unknown);
    expect(c.braceNoteKey, kBraceNoteUnstatedOne);
    expect(c.braceNoteArgs, <String>['Y']);
  });

  test('braced in one direction and unbraced in the other reads the longer',
      () {
    final ColumnsConfig c = columnsConfigOf(
      project: _project(x: 1, y: 2, conditions: true),
      fcu: 30,
      fy: 420,
    );
    expect(c.braceResolved, BraceState.unbraced);
    expect(c.effectiveLength.ratio, 1.20);
    expect(c.braceNoteKey, kBraceNoteFold);
  });

  test('a braced answer without the five conditions stays unknown', () {
    final ColumnsConfig c = columnsConfigOf(
      project: _project(x: 1, y: 1),
      fcu: 30,
      fy: 420,
    );
    expect(c.braceResolved, BraceState.unknown);
  });
}
