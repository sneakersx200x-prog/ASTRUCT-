// The card is the way the numbers leave the phone - a picture of a page - so the
// one thing it must never do is appear in a build that was not made to be
// measured. A block of frame numbers on the tools page of every install would be
// a change to the screen he uses, for a measurement he never asked for.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/diagnostics/frame_log.dart';
import 'package:astruct/screens/tools/tools_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('the tools page carries no frame card in an ordinary build',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: ToolsScreen()),
      ),
    ));
    await tester.pump();
    expect(find.text('FRAME LOG'), findsNothing);
    expect(kFrameLogEnabled, isFalse);
  });
}
