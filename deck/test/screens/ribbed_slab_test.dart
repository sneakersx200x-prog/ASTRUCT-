// The ribbed panel, held to the engine: the clause, the case, whether the code
// prints a table at all, and the two coefficients when it does.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/ribbed_slab.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/tools/slab_ribbed_two_way_tables.dart';
import 'package:astruct/screens/slab/slab_extras.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the table the code prints is the one the card names',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const RibbedSlabCard()));
    await tester.pump();
    for (final (String key, String value) in <(String, String)>[
      ('rb_wl', '4'),
      ('rb_r', '1.25'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final RibbedTwoWayBranch branch = ribbedTwoWayBranch(
      liveLoadKnm2: 4,
      flangeComplete: true,
    );
    expect(
      find.text(branch.clause),
      findsOneWidget,
      reason: 'the clause the engine names is not on the card',
    );
    expect(
      find.text(branch.caseInWords),
      findsOneWidget,
      reason: 'the case the engine names is not on the card',
    );

    final TwoWayAlphaBeta? ab = ribbedTwoWayAlphaBeta(
      r: 1.25,
      liveLoadKnm2: 4,
      flangeComplete: true,
    );
    expect(ab, isNotNull);
    expect(
      find.text(ab!.alpha.toStringAsFixed(4)),
      findsOneWidget,
      reason: 'alpha the table gives is not on the card',
    );
    expect(
      find.text(ab.beta.toStringAsFixed(4)),
      findsOneWidget,
      reason: 'beta the table gives is not on the card',
    );
  });
}
