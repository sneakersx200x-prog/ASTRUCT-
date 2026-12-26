import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/punching_screen.dart';

import 'app_frame.dart';

/// A grade the project does not hold is not a punching failure.
///
/// The capacity of the block goes with sqrt(f_cu): without the grade there is no
/// capacity, and no comparison to make. The screen printed FAIL in three places
/// for it - the sheet's chip, the shear block and the exact-method block - and a
/// man reading FAIL goes looking for a design problem that is really a field he
/// has not filled.
void main() {
  setUp(() {
    // A project with no grade entered: the field the capacity is computed in is
    // absent, which is the state a new project is in.
    AppState.instance.startProjectIfNone('punching no grade');
  });
  tearDown(() => AppState.instance.project = null);

  testWidgets('no grade: NOT COMPUTED, never FAIL, no Infinity', (
    tester,
  ) async {
    // A tall phone: the verdict block sits under the inputs, and a lazy list
    // does not build what it does not show.
    tester.view.physicalSize = const Size(1080, 7200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(appFrame(const PunchingScreen()));
    await tester.pumpAndSettle();

    // The defect this test was written for: FAIL was printed in three places
    // for a grade the project does not hold.
    expect(find.text('FAIL'), findsNothing);

    // And the numbers: with no grade the capacity is 0, and 0 in a denominator
    // printed "Infinity" on the sheet as if it were a ratio. A number that is
    // not a number is not printed as one.
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .toList();
    expect(texts.where((t) => t.contains('Infinity')), isEmpty);
    expect(texts.where((t) => t.contains('NaN')), isEmpty);
  });

  testWidgets('a grade typed as zero is not a grade', (tester) async {
    AppState.instance.project!.setValue('slab', 'fcu', 0.0);
    tester.view.physicalSize = const Size(1080, 7200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      appFrame(const PunchingScreen(key: ValueKey('zero-grade'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('FAIL'), findsNothing);
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .toList();
    expect(texts.where((t) => t.contains('Infinity')), isEmpty);
    expect(texts.where((t) => t.contains('NaN')), isEmpty);
  });
}
