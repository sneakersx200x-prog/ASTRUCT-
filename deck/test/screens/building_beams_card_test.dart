// كمرات المبنى, held to model_beams: the counts and the refusals on the card
// are the sweep's own, and a line with no design is named with the engine's
// reason instead of disappearing from the list.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_beams.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/building_beams_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: const Scaffold(
      body: SingleChildScrollView(child: BuildingBeamsCard()),
    ),
  ),
);

/// A whole building: three bays each way, five floors, every input the model
/// needs. No grades and no loads are entered, so the sweep refuses each line by
/// name - which is the full-building case this test is about.
Project _project() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5.0,
      'storeyHeights': <double>[3, 3, 3, 3, 3],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the sweep is the engine\'s own, on a whole building',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    // Nothing is designed until the sweep is run: opening the page is not work.
    expect(find.textContaining('Not designed yet'), findsOneWidget);
    expect(s.beams, isNull);

    await tester.tap(find.byKey(const ValueKey<String>('bb_run')));
    await tester.pump();

    // The same call the card makes, on the same model.
    final BuildingModel model = s.model!;
    final BeamsOnModel expected = beamsOnModel(model);
    expect(expected.lines, model.beamLines.length,
        reason: 'every line is either designed or refused, never dropped');
    expect(expected.designed.length + expected.refused.length,
        model.beamLines.length);

    // The card wrote the sweep to AppState, so the schedule and the plan read
    // the same list.
    expect(s.beams, isNotNull);
    expect(s.beams!.lines, expected.lines);

    // A whole building with no grades refuses by name, and the card prints the
    // line and the engine's own sentence.
    if (expected.refused.isNotEmpty) {
      final BeamOnModel first = expected.refused.first;
      expect(find.text(first.line.name), findsWidgets);
      expect(find.text(first.refusal!), findsOneWidget);
      expect(first.refusal, contains('grades'));
    }
    // Nothing reads as a design that was not made.
    expect(find.textContaining('Designed'), findsOneWidget);
  });

  testWidgets('no model is said, not swept', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    expect(find.textContaining('No model'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('bb_run')), findsNothing);
  });
}
