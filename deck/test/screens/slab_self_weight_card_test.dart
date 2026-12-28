// The slab's own weight is on the page, and it is the engine's figure with the
// engine's own arithmetic beside it.
//
// The card was not there at all: the engine weighed the floor and no screen
// asked it, so a reader saw the slab designed and never saw what a square metre
// of it weighs - the number every beam, column and footing under it inherits.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_self_weight.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) => AppScope(
  state: AppState(webFonts: false),
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

Project _p({double? thickness = 140, double? gConc = 25}) => Project(
  name: 'S',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{
      if (thickness != null) 'thickness': thickness,
    },
    if (gConc != null) 'loads': <String, dynamic>{'gConc': gConc},
  },
);

Future<void> _scrollToCard(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text(tr('the floor is weighed as a solid slab')),
    400,
    scrollable: find.byType(Scrollable).first,
  );
}

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('the weight is the engine\'s, with its arithmetic beside it',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(SlabScreen(
      project: _p(),
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 28)),
    )));
    await tester.pump();
    await _scrollToCard(tester);

    final SlabSelfWeight w = slabSelfWeight(
      const SlabSelfInputs(
        kind: SlabKind.solid,
        thicknessM: 0.14,
        concreteKnm3: 25,
      ),
    );
    expect(w.knm2, isNotNull, reason: 'the fixture is incomplete');
    final double? knm2 = w.knm2;
    if (knm2 == null) return;

    expect(find.text('${knm2.toStringAsFixed(2)} kN/m2'), findsOneWidget,
        reason: 'the figure the engine computed is not on the page');
    expect(find.text(w.working), findsOneWidget,
        reason: 'the arithmetic behind the figure is not printed');
  });

  testWidgets('a missing unit weight is named, and no figure is printed',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(SlabScreen(
      project: _p(gConc: null),
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 28)),
    )));
    await tester.pump();

    // The card is under the design and the cover: scroll to the row itself.
    await tester.scrollUntilVisible(
      find.text('· ${tr('Concrete unit weight')}'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('· ${tr('Concrete unit weight')}'), findsOneWidget,
        reason: 'the card does not name the value it is waiting for');
    expect(find.textContaining('3.50 kN/m2'), findsNothing,
        reason: 'a weight is printed from a density nobody entered');
  });
}
