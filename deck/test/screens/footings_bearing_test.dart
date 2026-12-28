// The footings page, held to the bearing engine: the pad the engine designs and
// the bearing of the column on it are two engines, and both have to reach the
// page. The bearing row is the one that was in the tree and on no screen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/bearing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_from_columns.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: child),
    ),
  );
}

ColumnsDesign _design() => ColumnsDesign(
      const ColumnsConfig(
        fcu: 30,
        fy: 400,
        keManual: 1.0,
        nFloors: 5,
        floorsPerGroup: 3,
      ),
      <ColumnLocation>[
        const ColumnLocation(
          id: 1,
          type: ColumnType.interior,
          reactionKN: 900,
          mxKNm: 40,
          myKNm: 30,
        ),
      ],
    );

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the bearing the engine computes is printed for every footing',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(FootingsScreen(design: _design())));
    await tester.pump();

    for (final (String key, String value) in <(String, String)>[
      ('qAllow', '250'),
      ('foundingDepth', '1.5'),
      ('cover', '50'),
      ('serviceRatio', '1.4'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final FootingsFromColumns out = footingsFromColumns(_design());
    final FootingsDesign pads = FootingsDesign(
      const FootingsConfig(
        qAllow: 250,
        foundingDepth: 1.5,
        coverOverrideMm: 50,
        correctedCover: true,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
      ),
      out.inputs,
    );
    expect(pads.results, isNotEmpty, reason: 'the engine must design at these inputs');

    for (int i = 0; i < pads.results.length; i++) {
      final FootingResult r = pads.results[i];
      final FootingInput f = out.inputs[i];
      final Check c = bearingCheck(
        fcuNPerMm2: 30,
        gammaC: 1.5,
        a1Mm2: f.columnBMm * f.columnHMm,
        a2Mm2: bearingA2FromSpread(
          widthMm: f.columnBMm,
          lengthMm: f.columnHMm,
          depthMm: r.thicknessMm,
          resistingSurfaceMm2: r.sizeBM * r.sizeLM,
        ),
        demandN: r.puKN * 1000,
      );
      expect(
        find.textContaining(
          '${c.value.toStringAsFixed(0)} / ${c.limit.toStringAsFixed(0)}',
        ),
        findsWidgets,
        reason: 'footing ${r.code}: the bearing row is not the engine\'s',
      );
    }
  });
}
