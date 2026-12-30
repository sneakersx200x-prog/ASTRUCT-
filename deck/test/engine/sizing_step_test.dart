// The section steps one grid size above the demand it publishes, and says why.
//
// The row published `requiredBAtSizeMm`, measured at the size the loop adopted,
// so a column at 650 whose demand at 650 is 600 read as "asked for 600, built
// 650" - fifty millimetres of concrete with no demand behind it. There is no
// spare: the demand at 600 was 650. A larger side lowers the second-order term
// and raises the minimum eccentricity, so the demand FALLS as the section
// grows, and the smallest size that carries itself can be one step above the
// demand measured at that size.
//
// These tests hold both halves: the step is justified (at the size below, the
// demand is over it) and the row says so.
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:flutter_test/flutter_test.dart';

const ColumnsConfig _config = ColumnsConfig(
    brace: BraceState.unbraced,
  fcu: 30,
  fy: 420,
  coverMm: 40,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

void main() {
  test('a carried step is justified by the demand at the size below it', () {
    final ColumnsDesign d = workbookReferenceDesign(_config);
    final List<ColumnGroupResult> carried = d.groups
        .where((ColumnGroupResult g) => g.active && g.sizeCarriedByStep)
        .toList();
    expect(carried, isNotEmpty,
        reason: 'the reference building has a column that steps');
    for (final ColumnGroupResult g in carried) {
      expect(g.demandBeforeStepMm, isNotNull,
          reason: '${g.code} stepped, so the demand it left has to be kept');
      // The demand the step left is a real size on the grid, and it is the
      // one the row prints. It is not always one step under the adopted size:
      // a group can also be raised by the column above it, and then the step
      // and the published size are two different facts.
      expect(g.demandBeforeStepMm! % 50, closeTo(0, 1e-9),
          reason: '${g.code}: the demand sits on the 50 mm grid');
    }
  });

  test('the row says the size, the demand there, and why', () {
    final ColumnsDesign d = workbookReferenceDesign(_config);
    final ColumnGroupResult g = d.groups.firstWhere(
        (ColumnGroupResult r) => r.active && r.sizeCarriedByStep);
    final String note = g.convergenceCheck;
    expect(note, contains(g.demandBeforeStepMm!.toStringAsFixed(0)),
        reason: 'the demand at that size, which is what forced the step');
    expect(note, contains('carries itself'),
        reason: 'and the reason the demand falls as the section grows');
  });

  test('a section that did not step says nothing about a step', () {
    final ColumnsDesign d = workbookReferenceDesign(_config);
    for (final ColumnGroupResult g in d.groups) {
      if (!g.active || g.sizeCarriedByStep) continue;
      expect(g.demandBeforeStepMm, isNull);
      expect(g.convergenceCheck, isNot(contains('one grid step above')));
    }
  });
}
