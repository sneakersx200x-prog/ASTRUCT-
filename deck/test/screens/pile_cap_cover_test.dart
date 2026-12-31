// The cover the engineer types on the cap page is the cover the cap is designed
// on, and the page says when there is none.
//
// Two defects this exists for:
//  1. the page opened on 75 and wrote it into the project on the first frame,
//     so the code's fallback became the engineer's number - the row could never
//     say "not entered" because the page had entered it for him;
//  2. the design read `footings/cover` only, so a cover typed on the cap page
//     reached the footing and not the cap. The cap's own key comes first now.
//
// The proof is the number the design reads, not the number on the page: a page
// that prints 100 beside a cap designed on 75 is the failure this measures.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<AppState> _open(WidgetTester t, Project p) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(p);
  await t.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      builder: (BuildContext c, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      debugShowCheckedModeBanner: false,
      home: const Scaffold(body: PileCapScreen()),
    ),
  ));
  await t.pump(const Duration(milliseconds: 300));
  await t.pump(const Duration(milliseconds: 300));
  return state;
}

void main() {
  testWidgets('a cover the page opens on is not a cover he entered', (
    WidgetTester t,
  ) async {
    final Project p = referenceProject();
    await _open(t, p);
    // The page opened, and the project holds no cap cover: the field says so
    // in words instead of showing the code's 75 as if he had typed it.
    expect(
      p.maybeNumber('pileCap', 'cover'),
      isNull,
      reason: 'the page wrote its own 75 into the project on the first frame, '
          'so the code fallback became a value the engineer never entered',
    );
    expect(
      find.text('مش مدخل'),
      findsWidgets,
      reason: 'the empty cover has to say it is empty',
    );
  });

  testWidgets('the typed cover reaches the design, not only the page', (
    WidgetTester t,
  ) async {
    final Project p = referenceProject();
    // A footing cover that disagrees, so "the cap's own key comes first" is
    // measured and not assumed.
    p.setValue('footings', 'cover', 50.0);
    // What the design reads before he types anything: the footing's 50, raised
    // by the code. The typed cover has to move this number, or the page and the
    // design are two different caps.
    final double before = pileDesignConfigOf(p).coverMm;
    final AppState state = await _open(t, p);

    await t.enterText(
      find.byKey(const ValueKey<String>('pileCap-cover')),
      '100',
    );
    await t.pump(const Duration(milliseconds: 300));

    expect(
      state.project!.maybeNumber('pileCap', 'cover'),
      100,
      reason: 'the number on the page is not the number the project holds',
    );
    final PileDesignConfig config = pileDesignConfigOf(state.project);
    expect(
      config.coverMm,
      greaterThan(before),
      reason: 'the design reads ${config.coverMm} mm with 100 typed on the page '
          'and $before with the field empty: the number never left the page',
    );
    expect(config.coverMm, greaterThanOrEqualTo(100));
  });
}
