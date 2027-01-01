// The drawing may be a picture of the app's defaults. The results may not.
//
// The flat slab page prefills thirteen fields with the app's own suggestions
// and marks each one "default", which is right: the reader has to see what he
// is entering. But the results tab printed `flatSlabDesign` over those same
// numbers - a design, on a building nobody described - and the mark beside the
// field does not un-print a result.
//
// So the tabs that are a verdict (results, checks) refuse while a default
// stands, and the drawing stays under one strip that says what it is.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/screens/flat_slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('the results refuse on the app\'s defaults, the drawing stays',
      (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.reset);
    final AppState app = AppState(isAr: true, webFonts: false);
    addTearDown(app.dispose);
    final p = referenceProject(name: 'reference');
    // The project holds nothing of the page's own numbers: every field is the
    // app's suggestion, which is the state a new project opens in.
    p.modules.remove('flatSlab');
    app.openProject(p);
    await tester.pumpWidget(
      AppScope(
        state: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: FlatSlabScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // The section tab: the drawing is there, and the strip above it says what
    // it is.
    expect(find.text('مرسوم على قيم افتراضية — مش تصميم'), findsOneWidget,
        reason: 'the drawing must say it is drawn on the defaults');

    // The results tab: no design number, and the card names the fields.
    await tester.ensureVisible(find.byKey(const ValueKey<String>('tab-3')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('tab-3')), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('مش محسوب'), findsWidgets,
        reason: 'the results must not print a design over the defaults');
    expect(find.textContaining('خانة لسه فيها القيمة الافتراضية'), findsOneWidget);

    // The checks tab: the same refusal, for the same reason.
    await tester.ensureVisible(find.byKey(const ValueKey<String>('tab-4')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('tab-4')), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('خانة لسه فيها القيمة الافتراضية'), findsOneWidget);
  });
}
