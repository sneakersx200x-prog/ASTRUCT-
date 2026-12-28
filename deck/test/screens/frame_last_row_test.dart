// A picture of the frame tab's last row at 1080x2400, after scrolling to the end.
//
// The report that opened this audit was "the Base row sits below the edge and
// cannot be reached". The tab returns a ListView from its root, so the row is
// reachable; this golden is the evidence, and it is the check that would have
// failed for a tab that really was a bare Column.
//
// First run creates the file: flutter test --update-goldens test/screens/frame_last_row_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('the frame tab scrolls to its last row at 1080x2400', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState state = AppState(webFonts: false, isAr: true)..navId = 'frame';
    addTearDown(state.dispose);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    final Finder page = find.byType(Scrollable).first;
    for (int i = 0; i < 10; i++) {
      await tester.drag(page, const Offset(0, -700));
      await tester.pump();
    }
    await expectLater(
      find.byType(AppShell),
      matchesGoldenFile('goldens/frame_1080x2400_last_row.png'),
    );
  });
}
