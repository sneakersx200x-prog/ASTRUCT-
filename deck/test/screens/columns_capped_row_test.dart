// A column the config's ceiling stopped short of its demand, on the page.
//
// The engine knows: `cappedByMaxDimMm`, the shortfall in `sizeShortfallMm`, and
// `publishedCarriesDemand` false. The engineer reads the page, so the page has
// to say it: a row that names the section limit and a row that carries the
// shortfall. An engine that knows and a page that does not is the same defect
// one screen over.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import '../fixtures/cover_fixture.dart';

ColumnsDesign _heavy() => ColumnsDesign(
  const ColumnsConfig(
    brace: BraceState.unbraced,
    coverMm: testCoverMm,
    fcu: 30,
    fy: 420,
    nFloors: 5,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  ),
  <ColumnLocation>[
    const ColumnLocation(
      id: 8,
      xIndex: 0,
      yIndex: 0,
      type: ColumnType.interior,
      reactionKN: 2500,
      deadKN: null,
      baseDeadKN: null,
      mxKNm: 300,
      myKNm: 150,
    ),
  ],
);

void main() {
  testWidgets('a capped column shows the limit and the shortfall',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final ColumnsDesign design = _heavy();
    final ColumnGroupResult g = design.groups.first;
    expect(g.cappedByMaxDimMm, isTrue,
        reason: 'the fixture has to reach the ceiling or the test proves nothing');
    expect(g.sizeShortfallMm, greaterThan(0));

    final AppState s = AppState(webFonts: false)..isAr = true;
    addTearDown(s.dispose);
    await tester.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Scaffold(body: ColumnsScreen(design: design)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final List<String> printed = <String>[
      for (final Text t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) t.data!,
    ];
    expect(printed.any((String l) => l.contains('حد المقطع')), isTrue,
        reason: 'the page names the section limit: ${printed.take(40).join(' | ')}');
    expect(
        printed.any((String l) =>
            l.contains('50') && l.contains('mm')),
        isTrue,
        reason: 'the page carries the shortfall the engine computed');
    // And the refusal names both numbers: what the design needs and what
    // stopped it. "Larger than your limit" leaves the reader to work out how
    // much, from a row that shows a section rather than a demand.
    expect(
        printed.any((String l) => l.contains('1050') && l.contains('1000')),
        isTrue,
        reason: 'the row names the demand and the ceiling: '
            '${printed.where((String l) => l.contains('حد')).join(' | ')}');
  });
}
