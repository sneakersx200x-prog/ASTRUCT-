// Every row on the board is in exactly one count.
//
// The board printed four counters, written by hand: pass, fail, review and not
// computed. The verdict enum has seven states, so every row that came out
// `silent`, `not checked by the engine` or `not applicable` was in the list and
// in none of the numbers - 39 rows of the reference building, and a board whose
// four counts added up to 501 over a list of 540. A reader who adds them up is
// told the app lost 39 checks, and he is right.
//
// The fix loops over CheckVerdict.values, so the counts add up by construction.
// This holds that: the numbers are the rows, every verdict present has a line,
// and a verdict with no rows has none.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState state) => AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: DashboardScreen()),
      ),
    );

/// The board's counters as printed: the number, then the verdict's own word.
///
/// The shape is `Row[Text(number), SizedBox, Text(label)]` and nothing else on
/// the page is that: the project card's lines start with an `Expanded`, so a
/// card count is never read as a board counter.
List<(int, String)> _counters(WidgetTester tester) {
  final List<(int, String)> out = <(int, String)>[];
  for (final Row r in tester.widgetList<Row>(find.byType(Row))) {
    if (r.children.length != 3) continue;
    final Widget first = r.children[0];
    final Widget second = r.children[1];
    final Widget third = r.children[2];
    if (first is! Text || second is! SizedBox || third is! Text) continue;
    final int? n = int.tryParse((first.data ?? '').trim());
    if (n == null) continue;
    out.add((n, third.data ?? ''));
  }
  return out;
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('astruct-counters');
  });

  tearDown(() async {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  setUpAll(() => useLanguageForSession('en'));

  Future<AppState> pump(WidgetTester tester, Project p) async {
    // The dashboard is a ListView with every page drawn above the project card:
    // at the default 800 x 600 the board is below the fold and is never built.
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState app =
        AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    app.openProject(p);
    await tester.pumpWidget(_host(app));
    await tester.pump();
    return app;
  }

  testWidgets('the counters are the rows, and no verdict is left out',
      (WidgetTester tester) async {
    final AppState app = await pump(tester, referenceProject());
    final List<ElementCheck> rows = app.checkRows();
    final List<(int, String)> counters = _counters(tester);

    expect(counters, isNotEmpty, reason: 'the board printed no counter at all');
    final int counted =
        counters.fold<int>(0, (int a, (int, String) c) => a + c.$1);
    expect(counted, rows.length,
        reason: 'the board counted $counted of ${rows.length} rows: '
            '${counters.map((c) => '${c.$1} ${c.$2}').join(' · ')} - the '
            'difference is rows a reader cannot see');

    for (final CheckVerdict v in CheckVerdict.values) {
      final int n = rows.where((ElementCheck r) => r.check.verdict == v).length;
      final bool printed = counters.any(((int, String) c) => c.$2 == v.label());
      expect(printed, n > 0,
          reason: n > 0
              ? '${n} rows are ${v.label()} and the board prints no line for '
                  'them: a verdict with no counter is a check nobody sees'
              : 'the board prints a line for ${v.label()} with no rows behind '
                  'it');
    }
  });

  testWidgets('a counter with no rows is not printed', (WidgetTester tester) async {
    // The empty project has no rows at all, so the board prints its door and no
    // counter. A zero printed there would be a number about nothing.
    await pump(
      tester,
      Project(name: 'Villa', modules: <String, Map<String, dynamic>>{}),
    );
    expect(_counters(tester), isEmpty,
        reason: 'the board printed a counter over a list with no rows');
  });
}
