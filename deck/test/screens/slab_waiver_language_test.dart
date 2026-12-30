// The deflection exemption card, in the reader's language.
//
// Two labels on this card were printed raw for a while: `tr()` was called and
// the dictionary had neither sentence, so the Arabic page showed "the use is
// ordinary" and "the finishes tolerate the deflection". A missing dictionary
// entry is silent - tr() returns its key - so nothing failed and the page
// looked fine to anyone who does not read Arabic.
//
// This walks every Text the card prints and fails on a sentence that is still
// English: a run of five Latin letters outside the units and codes the page is
// allowed to print.
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Latin words the page may print: units, clause numbers and the symbols a
/// reader expects to see in Latin on an Arabic sheet.
final RegExp _allowed = RegExp(
  r'^(kN/m2|kN/m²|kN|mm|m|MPa|C\d+|fy|fcu|L/S|beta_p|ECP|Eq|p\.|cl\.|[\d\W]+)$',
);

void main() {
  testWidgets('the waiver card prints no English sentence', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState s = AppState(webFonts: false)..isAr = true;
    addTearDown(s.dispose);
    s.openProject(Project(
      name: 'إعفاء',
      modules: <String, Map<String, dynamic>>{
        'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0, 'thickness': 140.0},
        'model': <String, dynamic>{'slabThicknessM': 0.14},
      },
    ));

    await tester.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Scaffold(body: SlabScreen(project: s.project)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    // The card is below the fold on a phone: scroll until its title is built.
    for (int i = 0;
        i < 14 && find.textContaining('4-3-2').evaluate().isEmpty;
        i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pump();
    }

    final List<String> printed = <String>[
      for (final Text t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) t.data!,
    ];
    final List<String> english = <String>[];
    for (final String line in printed) {
      for (final RegExpMatch m
          in RegExp(r'[A-Za-z][A-Za-z ]{4,}').allMatches(line)) {
        final String run = m.group(0)!.trim();
        if (run.split(' ').length < 2 && run.length < 6) continue;
        if (_allowed.hasMatch(run)) continue;
        english.add(run);
      }
    }
    expect(english, isEmpty,
        reason: 'these English runs print on the Arabic slab page: $english');
  });
}
