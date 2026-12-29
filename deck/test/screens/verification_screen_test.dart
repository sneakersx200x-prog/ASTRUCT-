// The verification tab, held to the two things that make it useful: the order
// a reader needs (what failed first) and a page that exists for the counter to
// open.
//
// The rows were collected for weeks and printed nowhere. The slab's clause rows
// are the case that proved it: a 180 mm panel said FAIL on item 9 and no page in
// the app showed the sentence.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/screens/results/verification_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

ElementCheck _row(String id, CheckVerdict v) => ElementCheck(
      elementId: id,
      elementName: 'Slab $id',
      check: Check(
        id: id,
        nameKey: 'a row',
        verdict: v,
        source: const SourceRef.method('a test'),
        noteEn: 'a sentence',
      ),
    );

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = false;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  tearDown(clearLanguageOverride);

  test('the failed row comes first, then the one that was not computed, and a '
      'pass comes last', () {
    // Field moved: the verdict of each row. The page's order is the reader's:
    // he opens it to find the problem, so a page that starts with green rows
    // makes him scroll for it.
    final List<ElementCheck> rows = <ElementCheck>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.notComputed),
      _row('c', CheckVerdict.fail),
      _row('d', CheckVerdict.pass),
      _row('e', CheckVerdict.review),
    ];
    final List<ElementCheck> ordered = verificationOrder(rows);
    expect(ordered.map((ElementCheck r) => r.elementId).toList(),
        <String>['c', 'b', 'e', 'a', 'd'],
        reason: 'fail, not computed, review, then the passes in engine order');
  });

  test('the counter row on the results board names this page', () {
    // Field moved: the project, from none to none - the families list is built
    // without a reading here, and the element-checks row still names the page
    // it opens. A row that carries no id is a count with nowhere to go.
    final List<FamilyRow> families = ResultsData.familiesForTest();
    final FamilyRow checks =
        families.firstWhere((FamilyRow r) => r.id == 'element_checks');
    expect(checks.navId, 'checks');
    expect(screenFor('checks'), isNotNull,
        reason: 'an id that opens nothing is a broken row');
  });

  testWidgets('a failed row, a not-computed row and a pass, as the page draws '
      'them', (WidgetTester tester) async {
    // Field moved: the verdict of each of the three rows. This is the golden of
    // the page's own tile: the mark, the element and the row's name, the two
    // numbers, the sentence, the line that says what would compute it, and the
    // clause with its page.
    await tester.binding.setSurfaceSize(const Size(390, 720));
    await tester.pumpWidget(_host(Column(children: <Widget>[
      for (final ElementCheck r in verificationOrder(<ElementCheck>[
        _row('pass', CheckVerdict.pass),
        _row('none', CheckVerdict.notComputed),
        _row('fail', CheckVerdict.fail),
      ]))
        Padding(padding: const EdgeInsets.all(8), child: CheckTile(row: r)),
    ])));
    await tester.pumpAndSettle();
    await expectLater(find.byType(Column).first,
        matchesGoldenFile('goldens/verification_tab.png'));
  });

  testWidgets('the page opens, and says why when there is no project',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    await tester.pumpWidget(_host(const VerificationScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Verification'), findsWidgets);
    expect(find.textContaining('no project is open'), findsOneWidget);
  });
}
