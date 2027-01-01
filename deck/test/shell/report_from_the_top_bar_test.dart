// The defect report is reachable from the page the defect is on.
//
// It was reachable from the tools page only, and the report records the page it
// was opened from, so every report said tools. The bar is the one widget every
// screen renders, and the card opens in a sheet rather than on a page of its
// own: a page would put itself last in the trail and move the defect one step
// back instead of closing the gap.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/tools/feedback_card.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('the report opens from the page he is on, and the trail says so',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState app =
        AppState(isAr: true, themeMode: ThemeMode.dark, webFonts: false);
    addTearDown(app.dispose);
    app.setNav('modules');
    app.setNav('columns');
    await t.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const AppShell(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));

    expect(find.byIcon(Icons.bug_report_outlined), findsOneWidget,
        reason: 'the bar carries no way to report a defect');
    await t.tap(find.byIcon(Icons.bug_report_outlined));
    await t.pumpAndSettle();

    expect(find.byType(FeedbackCard), findsOneWidget,
        reason: 'the entry opened nothing');
    // The trail the report writes, before anything else touches it.
    expect(app.navId, 'columns',
        reason: 'opening the report moved the reader to ${app.navId}, so the '
            'report would name the wrong page');
    expect(app.navTrail.last, 'columns',
        reason: 'the trail ends at ${app.navTrail.last}, not the page he was on');
  });
}
