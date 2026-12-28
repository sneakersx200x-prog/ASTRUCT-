// The reports page offers one export for the whole set, says why when the set
// cannot be written, and never shows the reader a path or a system exception.
//
// A button that is pressed and then fails teaches the reader nothing, so a row
// the engine does not speak for is disabled with the reason beside it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_action.dart';
import 'package:astruct/screens/reports/reports_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

/// A project whose slab is whole: the five the section is made of and the four
/// the panel is designed from.
Project _slabProject() => Project(
  name: 'Nile building',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{
      'fcu': 30.0,
      'fy': 400.0,
      'cover': 25.0,
      'barDia': 12.0,
      'thickness': 140.0,
      'spanM': 4.0,
      'otherSpanM': 6.0,
      'wu': 12.0,
      'continuity': 1.0,
    },
  },
);

Widget _host(AppState state, {Future<ReportSaved> Function({
  required String fileName,
  required Future<List<int>> Function() build,
})? save}) =>
    AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: Scaffold(body: ReportsScreen(save: save)),
      ),
    );

void main() {
  // The page prints its words through the dictionary: the language is pinned
  // before the first pump so the test measures the screen and not the ambient
  // language.
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('a project with nothing computed offers no export, and says why',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(Project(name: 'Empty'));
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(find.text(tr('The whole project')), findsOneWidget);
    // Every member the set knows about is listed, and every one of them says it
    // is not ready: a project with nothing computed exports nothing.
    expect(find.text(tr('not ready')), findsWidgets,
        reason: 'the members are not listed with their state');
    expect(find.text(tr('ready')), findsNothing);
    // The two exports this build has no path for say so, and are disabled.
    expect(find.text(tr('Plates (DXF)')), findsOneWidget);
    expect(find.text(tr('the export path is not built yet')), findsNWidgets(2));

    final Iterable<TextButton> buttons =
        tester.widgetList<TextButton>(find.byType(TextButton));
    expect(buttons, isNotEmpty);
    for (final TextButton b in buttons) {
      expect(b.onPressed, isNull,
          reason: 'a sheet is offered for a project that cannot make it');
    }
  });

  testWidgets('a write that fails says so in words, without a path or a stack',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_slabProject());
    await tester.pumpWidget(_host(state, save: ({
      required String fileName,
      required Future<List<int>> Function() build,
    }) async {
      throw Exception('disk full at /data/user/0/app/files/reports/x.pdf');
    }));
    await tester.pump();

    expect(find.text(tr('Slab')), findsWidgets,
        reason: 'the slab the project holds is not listed as a member');
    // The whole set is the first button on the page.
    await tester.tap(find.byType(TextButton).first);
    await tester.pump();
    await tester.pump();

    expect(find.textContaining(tr('the file was not written')), findsOneWidget,
        reason: 'the row swallowed the reason the file was not written');
    // The exception's own words and the path inside them are the app's business,
    // not the reader's: neither reaches the screen.
    expect(find.textContaining('disk full'), findsNothing);
    expect(find.textContaining('/data/user'), findsNothing);
  });
}
