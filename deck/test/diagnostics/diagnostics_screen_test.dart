// The diagnostics screen shows what the fault file holds, and says so when it
// holds nothing.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/diagnostics_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: child,
  ),
);

void main() {
  testWidgets('twenty-five faults show the last twenty, and an empty file says '
      'nothing has failed', (WidgetTester tester) async {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      _page(state, const DiagnosticsScreen(lines: <String>[])),
    );
    await tester.pump();
    expect(find.text('Nothing has failed on this phone yet.'), findsOneWidget);

    // A new screen, not the same State handed new lines: the widget type is
    // the same and Flutter would keep the State it already has.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _page(
        state,
        DiagnosticsScreen(
          lines: <String>[for (int i = 1; i <= 25; i++) 'fault number $i'],
        ),
      ),
    );
    await tester.pump();

    // The list is lazy: the first of the twenty is on screen, the twenty-fifth
    // is at the end of it, and the fifth - which is not among the twenty - is
    // nowhere.
    expect(find.textContaining('fault number 6'), findsOneWidget,
        reason: 'the oldest of the last twenty is not at the top of the list');
    expect(find.textContaining('fault number 5'), findsNothing,
        reason: 'more than twenty lines are on the screen');
    await tester.scrollUntilVisible(
      find.textContaining('fault number 25'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('fault number 25'), findsOneWidget,
        reason: 'the newest fault is not on the screen');
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
  });
}
