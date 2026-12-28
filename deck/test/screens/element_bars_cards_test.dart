// The two element-bar cards, held to bar_schedules: the sentence a row prints
// when it has no number, and the sentence the card prints when it has no
// design. Neither may be a zero and neither may be a dash - a dash reads as
// "the page did not load", and a zero reads as a bar count somebody computed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/screens/foundation/element_bars_cards.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s, Widget card) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: SingleChildScrollView(child: card)),
  ),
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('a row with no number prints its sentence, not a zero',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);

    // A footing with no grades: the schedule refuses by name instead of
    // counting bars off a section nobody could size.
    const FootingsConfig config = FootingsConfig(qAllow: 250, foundingDepth: 1.5);
    final FootingsDesign design = FootingsDesign(
      config,
      <FootingInput>[
        const FootingInput(
          code: 'F1',
          type: FootingType.isolated,
          puKN: 1500,
          columnBMm: 500,
          columnHMm: 500,
          mxKNm: 20,
          myKNm: 10,
        ),
      ],
    );
    expect(design.results, isEmpty,
        reason: 'no grades, no footing design - the engine refuses');

    // The schedule is asked for a design that does not exist, which is the case
    // a card can still be handed: it must say what is missing.
    await tester.pumpWidget(
      _host(s, const FootingBarsCard(config: config, design: null)),
    );
    await tester.pump();
    expect(find.textContaining('No footing design yet'), findsOneWidget);

    // And the engine's own refused schedule is a sentence per row, never a
    // count: the card prints what the engine gives.
    final ElementSchedule refused = footingsRefusedSchedule(config);
    final Iterable<BarScheduleRow> sentences =
        refused.rows.where((BarScheduleRow r) => r.cannotCount.isNotEmpty);
    expect(sentences, isNotEmpty,
        reason: 'a refused schedule states why, it does not count zero');
  });

  testWidgets('a column design with no active group says which', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s, const ColumnBarsCard(design: null)));
    await tester.pump();

    expect(find.textContaining('No column design yet'), findsOneWidget);
    expect(find.text('0'), findsNothing,
        reason: 'an empty card must not print a count of zero bars');
  });
}
