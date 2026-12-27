// The columns screen shows the design, and says why when there is none.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/columns/columns_screen.dart';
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

BuildingModel _model() => BuildingModel(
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

  testWidgets('no grades: the screen says what is missing and designs nothing', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    await tester.pumpWidget(_host(ColumnsScreen(model: _model(), config: const ColumnsConfig())));
    await tester.pump();
    expect(find.textContaining('ناقص'), findsWidgets);
    // The list is Arabic on an Arabic screen: a key that reaches the text
    // untranslated is the same defect as an English sentence.
    expect(find.textContaining('رتبة الخرسانة'), findsWidgets);
    expect(find.textContaining('columns.missing'), findsNothing);
  });

  testWidgets('with grades the groups are listed', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    await tester.pumpWidget(_host(ColumnsScreen(
      model: _model(),
      config: const ColumnsConfig(fcu: 30, fy: 400, nFloors: 2),
    )));
    await tester.pump();
    expect(find.textContaining('مجموعة'), findsWidgets);
  });
}
