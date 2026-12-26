import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/portal_frame_screen.dart';

import 'app_frame.dart';

/// The scan called the portal frame clean. This is the evidence, on the screen
/// a man uses: a grade the project does not hold is refused by name, and no
/// verdict is printed from it.
///
/// The engine itself throws on a zero grade (the frame's stiffness is zero and
/// the solver refuses a singular matrix), so the screen's refusal is the only
/// thing standing between a user and that crash. It is tested here rather than
/// assumed.
void main() {
  setUp(() {
    final p = AppState.instance.startProjectIfNone('portal frame');
    // No grades: the project holds none, which is the state a new project is in.
    p.setValue('slab', 'fcu', 0.0);
    p.setValue('slab', 'fy', 0.0);
  });
  tearDown(() => AppState.instance.project = null);

  testWidgets('no grade: the screen names what is missing and designs nothing', (
    tester,
  ) async {
    await tester.pumpWidget(appFrame(const PortalFrameScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // The refusal is on the screen, with the input named. It sits under the
    // inputs, so the list is scrolled to it the way a reader scrolls.
    await tester.scrollUntilVisible(
      find.textContaining('Inputs missing'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump();
    expect(find.textContaining('Inputs missing'), findsOneWidget);
    expect(
      find.textContaining('Nothing below is computed'),
      findsOneWidget,
      reason: 'the refusal says what it stops, not only what it needs',
    );
    // The sheet carries the invalid state, not a verdict.
    expect(find.text('INVALID INPUT'), findsWidgets);
    // And no working verdict is printed anywhere on it.
    expect(find.text('WORKING'), findsNothing);
  });
}
