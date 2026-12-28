// جدول حديد الكمرات: an empty schedule says which empty it is.
//
// The claim on the card is that a schedule with no rows explains itself instead
// of showing a blank table that reads as a page that did not load. A building
// with no grades is exactly that case: every line is refused, so the schedule
// has no rows, and the card must say so in words.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/bar_schedule_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: const Scaffold(
      body: SingleChildScrollView(child: BarScheduleCard()),
    ),
  ),
);

Project _project() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6],
      'floors': 2.0,
      'storeyHeights': <double>[3, 3],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('an empty schedule says which empty, not a blank table',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    expect(find.textContaining('Not built yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('bs_run')));
    await tester.pump();

    // The same call the card makes: no grades on this project, so every line is
    // refused and the schedule comes back with no rows.
    final BuildingModel model = s.model!;
    final BarSchedule expected = scheduleForModel(model);
    expect(expected.rows, isEmpty,
        reason: 'a project with no grades has no designable line');

    expect(find.textContaining('came back with no rows'), findsOneWidget);
    expect(find.textContaining('Rows'), findsNothing,
        reason: 'an empty schedule must not print a row count of 0');
  });

  testWidgets('no model is a sentence about the model', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    expect(find.textContaining('No model'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('bs_run')), findsNothing);
  });
}
