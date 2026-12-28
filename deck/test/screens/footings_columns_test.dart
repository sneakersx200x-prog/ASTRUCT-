// The header and the row are one grid, and this measures it.
//
// Seven labels over seven cells, both laid out by the same Row in the same
// direction. A reader who sees two numbers glued together may be reading a
// layout defect - a row drawn one way under a header drawn the other - and the
// only way to tell a defect from a tight gap is to measure where each cell sits
// against the label above it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('every value sits under its own header', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.dark,
      webFonts: false,
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Scaffold(
          body: FootingsScreen(
            design: ColumnsDesign(
              const ColumnsConfig(
                fcu: 30,
                fy: 400,
                topEndCase: ColumnEndCase.two,
                bottomEndCase: ColumnEndCase.two,
              ),
              const <ColumnLocation>[
                ColumnLocation(
                  id: 1,
                  type: ColumnType.interior,
                  reactionKN: 1500,
                  deadKN: null,
                  baseDeadKN: null,
                  mxKNm: 60,
                  myKNm: 40,
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    for (final (String k, String v) in <(String, String)>[
      ('qAllow', '250'),
      ('foundingDepth', '1.5'),
      ('cover', '75'),
      ('serviceRatio', '1.44'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(k)), v);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 300));

    final List<String> headers = <String>[
      tr('Code'),
      tr('Pu'),
      tr('Mx'),
      tr('My'),
      tr('Size'),
      tr('q max'),
      tr('Uti'),
    ];
    final List<double> headerX = <double>[
      for (final String h in headers) tester.getRect(find.text(h).first).center.dx,
    ];
    // The first data row: its code is C1, and its seven cells are the seven
    // texts between it and the row's end.
    final Rect code = tester.getRect(find.text('C1').first);
    final List<String> values = <String>[
      'C1',
      for (final String s in <String>['1041', '62.51', '100', '2.25×2.25', '233', '0.93'])
        if (find.text(s).evaluate().isNotEmpty) s,
    ];
    expect(values.length, headers.length,
        reason: 'the row has ${values.length} cells over ${headers.length} '
            'labels: $values');
    for (int i = 0; i < values.length; i++) {
      final double x = tester.getRect(find.text(values[i]).first).center.dx;
      // The measured offsets are printed, so a report can quote them instead of
      // a screenshot.
      // ignore: avoid_print
      print('col $i ${headers[i]} at ${headerX[i].toStringAsFixed(1)} '
          'value ${values[i]} at ${x.toStringAsFixed(1)} '
          'offset ${(x - headerX[i]).toStringAsFixed(1)}');
      expect((x - headerX[i]).abs(), lessThan(24),
          reason: 'cell $i (${values[i]}) sits at $x, its label '
              '(${headers[i]}) at ${headerX[i]}');
    }
    expect(code.width, greaterThan(0));
    clearLanguageOverride();
  });
}
