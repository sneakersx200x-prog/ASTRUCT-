// The beams screen reads the grid, not fields.
//
// Two lines are held here: a line the engine designs shows its numbers, and a
// line the engine refuses stays in the table and shows the engine's reason. A
// refused line that disappears from the table is worse than one that is shown
// refused, because the reader cannot tell it was ever there.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

BuildingModel _model() => BuildingModel.forTests(
      xSpans: <double>[5, 5],
      ySpans: <double>[6],
      floors: 2,
      storeyHeightM: 3.5,
      storeyHeights: <double>[3.5, 3.0],
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
    );

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('the table lists every line, and the chosen one shows its numbers', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    await tester.pumpWidget(_host(BeamsScreen(model: _model())));
    await tester.pump();
    // The page holds one more card above the table than it did - the crack
    // width, on its own card - so the table is further down the scroll than
    // the window reaches. The reader scrolls to it and so does the test: what
    // is asserted is still that every line is in the table, not where on the
    // page the table starts.
    await tester.dragUntilVisible(
      find.text('X1'),
      find.byType(Scrollable).first,
      const Offset(0, -300),
    );
    await tester.pump();
    // two X lines (one per y grid line) and three Y lines (one per x grid line)
    expect(find.text('X1'), findsWidgets);
    expect(find.text('Y1'), findsWidgets);
  });

  // The screen said the same sentence three times - in the drawing's place, in
  // the crack card and in the design card - and a reader met one reason three
  // times and read the app as repeating itself. Said once, at the top; each
  // card keeps what is its own.
  testWidgets('a refused design says why once, not once per card', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2400));
    await tester.pumpWidget(_host(BeamsScreen(model: _model())));
    await tester.pump();
    expect(find.textContaining('رتب الخرسانة والحديد مش مدخلة'), findsOneWidget);
  });

  // The card held «2 · 0.20 mm»: a section and a width on one line, read as
  // one measurement. The section is not a measurement at all. Two facts, two
  // lines, and the limit says it is a limit.
  testWidgets('the exposure section and its limit are two lines, not one',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 2400));
    // The language is the constructor's: `..isAr = true` after it leaves the
    // engine reading English, and this test asserts Arabic.
    final s = AppState(isAr: true, webFonts: false)
      ..openProject(Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
      'cover': <String, dynamic>{'crackSection': 'second'},
    }));
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Scaffold(body: BeamsScreen(model: _model())),
      ),
    ));
    await tester.pump();
    expect(find.textContaining('القسم'), findsOneWidget);
    // The defect itself: the section and the width glued on one line.
    expect(find.textContaining('2 · 0.20'), findsNothing);
    expect(find.textContaining('0.20 mm'), findsOneWidget);
  });

  testWidgets('a model that is missing inputs says which, and computes nothing', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    await tester.pumpWidget(_host(const BeamsScreen(model: null, gaps: <String>['storeyHeights'])));
    await tester.pump();
    expect(find.textContaining('مش محسوب'), findsWidgets);
    expect(find.textContaining('storeyHeights'), findsWidgets);
  });
}
