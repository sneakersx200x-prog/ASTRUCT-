// The journey, not the write.
//
// The slab page used to keep its thickness to itself: `slab/thickness` in
// millimetres, while the beam reads `model/slabThicknessM` in metres. Both
// pages were right on their own and the reader in between saw nothing, so the
// beam said the slab thickness was missing with the number on the slab page in
// front of him. A test that only asked the project for a key would have passed
// on the page that wrote the wrong one, so this one walks the two pages.
//
//   flutter test test/screens/slab_thickness_reaches_the_beam_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _page(AppState s, Widget child) => AppScope(
      state: s,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
        home: Scaffold(body: child),
      ),
    );

/// The text the beam prints for the gaps it cannot design without.
String _beamGaps(WidgetTester t) => find
    .descendant(of: find.byType(BeamsScreen), matching: find.byType(Text))
    .evaluate()
    .map((Element e) => (e.widget as Text).data ?? '')
    .firstWhere((String s) => s.contains('missing'), orElse: () => '');

void main() {
  testWidgets('a thickness typed on the slab page is the beam\'s thickness',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 3000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);

    final AppState s = AppState(isAr: false, webFonts: false);
    addTearDown(s.dispose);
    final Project p = Project(name: 'journey');
    s.openProject(p);

    await t.pumpWidget(_page(s, const SlabScreen()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    t.takeException();

    // 377, not a default: the model's own fallbacks are 140, 200 and 250, so a
    // default arriving instead of the typed number reads as a pass.
    await t.enterText(find.byKey(const ValueKey<String>('thickness')), '377');
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    expect(p.maybeNumber('slab', 'thickness'), 377.0,
        reason: 'the slab page keeps its own field in millimetres');
    expect(p.maybeNumber('model', 'slabThicknessM'), 0.377,
        reason: 'and the model holds the same number in metres, where the '
            'beam reads it');

    // The next page, on the same project.
    await t.pumpWidget(_page(s, const BeamsScreen()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    t.takeException();

    expect(s.modelGaps, isNot(contains('slabThicknessM')),
        reason: 'the beam asks for a thickness the project already holds');
    expect(_beamGaps(t), isNot(contains('the slab thickness')),
        reason: 'and the page does not print it as missing');
  });
}
