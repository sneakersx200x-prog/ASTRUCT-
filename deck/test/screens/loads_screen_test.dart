// The loads page, held to loads_engine: the design load on the page is the
// chain's own, and a missing input stops it and is named.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/loads_engine.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/loads/loads_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: const Scaffold(body: LoadsScreen()),
  ),
);

Project _project() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[4, 4, 4],
      'floors': 5.0,
      'storeyHeights': <double>[3.5, 3, 3, 3, 3],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the design load on the page is the chain\'s own',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    // The thickness comes from the model; the seven are typed.
    expect(find.textContaining('not computed'), findsWidgets);

    for (final (String key, String value) in <(String, String)>[
      ('ld_fin', '2.5'),
      ('ld_plas', '0.5'),
      ('ld_part', '1.5'),
      ('ld_extra', '0.5'),
      ('ld_rfin', '3.0'),
      ('ld_live', '2.0'),
      ('ld_rlive', '1.5'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final LoadsResult? r = computeLoads(
      const LoadsInputs(
        gConc: 25,
        tSlab: 140,
        finishes: 2.5,
        plaster: 0.5,
        partitions: 1.5,
        extra: 0.5,
        roofFinishes: 3.0,
        live: 2.0,
        roofLive: 1.5,
      ),
    );
    expect(r, isNotNull, reason: 'the chain must run at these inputs');
    expect(
      find.text('${r!.ultimate.toStringAsFixed(3)} kN/m2'),
      findsOneWidget,
      reason: 'the design load the chain computed is not on the page',
    );
    expect(
      find.text('${r.service.toStringAsFixed(3)} kN/m2'),
      findsOneWidget,
      reason: 'the service load the chain computed is not on the page',
    );
  });
}
