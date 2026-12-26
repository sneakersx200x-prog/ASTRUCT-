import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/pile_cap_engine.dart';
import 'package:astruct/pile_cap_screen.dart';

import 'app_frame.dart';

/// A grade typed as zero is not a grade.
///
/// The cap's capacity goes with sqrt(f_cu): at zero the capacities are zero, and
/// every ratio over them came out either 0 - which reads as a pass - or
/// infinite, which reads as a fail. `missing` tested null only, so a zero was a
/// grade and the design ran on it.
void main() {
  test('a zero grade is refused like an absent one', () {
    PileCapInput withGrade(double? fcu) =>
        PileCapInput(fcu: fcu, fy: 400, maxAggregateMm: 20);

    expect(PileCapDesign.tryFrom(withGrade(null)), isNull);
    expect(PileCapDesign.tryFrom(withGrade(0)), isNull);
    expect(
      withGrade(0).missing,
      contains('the concrete grade f_cu'),
      reason: 'the refusal names the grade',
    );
    // A real grade still designs, so the refusal is not a blanket one.
    expect(PileCapDesign.tryFrom(withGrade(30)), isNotNull);
  });

  testWidgets('the screen says NOT COMPUTED for a zero grade, not a verdict', (
    tester,
  ) async {
    final p = AppState.instance.startProjectIfNone('pile cap zero grade');
    p.setValue('slab', 'fcu', 0.0);
    addTearDown(() => AppState.instance.project = null);

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(appFrame(const PileCapScreen()));
    await tester.pumpAndSettle();

    expect(find.text('FAIL'), findsNothing);
    expect(find.textContaining('NOT COMPUTED'), findsWidgets);

    // The screen writes its input on a debounce; let the timer land before the
    // tree is disposed, or the binding reports it.
    await tester.pump(const Duration(seconds: 2));
  });
}
