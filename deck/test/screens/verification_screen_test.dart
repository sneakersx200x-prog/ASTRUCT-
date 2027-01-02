// The verification tab, held to the two things that make it useful: the order
// a reader needs (what failed first) and a page that exists for the counter to
// open.
//
// The rows were collected for weeks and printed nowhere. The slab's clause rows
// are the case that proved it: a 180 mm panel said FAIL on item 9 and no page in
// the app showed the sentence.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/screens/results/verification_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The fonts the app ships, loaded into the test binding so a golden shows the
/// words and not the boxes the test engine draws without a font.
String _materialIcons() {
  // The Flutter SDK's own copy, found from the tool's location: the test
  // binding does not ship it, and an icon without it is a box.
  final String sdk = Platform.environment['FLUTTER_ROOT'] ?? '';
  if (sdk.isNotEmpty) {
    final String p = '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(p).existsSync()) return p;
  }
  // The repository's own copy, so a machine without the SDK cache still
  // draws the icons instead of the boxes that font would put there.
  return 'test/fixtures/fonts/MaterialIcons-Regular.otf';
}

Future<void> _loadFonts() async {
  for (final MapEntry<String, String> f in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    // The icon font the app ships with its icons; without it a golden draws a
    // box where a verdict's mark belongs.
    'MaterialIcons': _materialIcons(),
  }.entries) {
    final FontLoader loader = FontLoader(f.key);
    final Uint8List bytes = File(f.value).readAsBytesSync();
    loader.addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

ElementCheck _row(String id, CheckVerdict v) => ElementCheck(
      elementId: id,
      elementName: 'Slab $id',
      elementKey: 'Slab {0}',
      elementCode: id,
      check: Check(
        id: id,
        nameKey: 'a row',
        verdict: v,
        source: const SourceRef.method('a test'),
        noteEn: 'a sentence',
      ),
    );

Widget _host(Widget child, {bool isAr = false, AppState? state}) {
  // The language is the constructor's: `..isAr = true` after it leaves the
  // engine reading English, because the state sets its language when it is
  // made, not when the field is set.
  final AppState s = state ?? AppState(isAr: isAr, webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: isAr, webFonts: false),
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
    await _loadFonts();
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
  }, tags: 'golden');


  testWidgets('a real clause row, in Arabic, with its numbers isolated',
      (WidgetTester tester) async {
    // Field moved: the language, to Arabic, and the row, to a real one the
    // engine made - item 9 on a 180 mm panel. This is the golden that shows the
    // sentence an Arabic phone prints, with each number in its own isolate so it
    // does not read backwards inside the line.
    await _loadFonts();
    useLanguageForSession('ar');
    final TwoWayDesign d = designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 5.0,
      wuKnm2: 12.0,
      wDeadKnm2: 6.0,
      wLiveKnm2: 2.0,
      fcu: 25,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
      thicknessOverrideMm: 180,
    )!;
    final Check top = slabClauseChecks(d, elementId: 'S1')
        .firstWhere((Check c) => c.id == 'top_mesh_short');
    await tester.binding.setSurfaceSize(const Size(390, 340));
    await tester.pumpWidget(_host(Column(children: <Widget>[
      Padding(
        padding: const EdgeInsets.all(8),
        child: CheckTile(
          row: ElementCheck(elementId: 'S1', elementName: 'بلاطة S1', elementKey: 'Slab {0}', elementCode: 'S1', check: top),
        ),
      ),
    ]), isAr: true));
    await tester.pumpAndSettle();
    // Regenerated on 31 Dec: the unit moved onto the number it belongs to
    // (`0.0 mm2/m = 54.0` became `270.0 mm2/m = 54.0`), which is the isolation
    // work of that day, not a stray glyph. The old picture was taken before it,
    // so this golden was 0.38% short on one equation and nothing else. If it
    // ever fails again, compare the two numbers before regenerating: a unit
    // that drifts back to the end of the line is the change to catch.
    await expectLater(find.byType(Column).first,
        matchesGoldenFile('goldens/verification_tab_ar.png'));
  }, tags: 'golden');


  testWidgets('the whole tab, in Arabic: every clause row the panel makes',
      (WidgetTester tester) async {
    // Field moved: the list, from three invented rows to the eight a real panel
    // makes. This is the picture of the page: element and row name in Arabic,
    // the verdict, the two numbers, the sentence, and the clause with its page.
    await _loadFonts();
    useLanguageForSession('ar');
    final TwoWayDesign d = designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 5.0,
      wuKnm2: 12.0,
      wDeadKnm2: 6.0,
      wLiveKnm2: 2.0,
      fcu: 25,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
      thicknessOverrideMm: 180,
    )!;
    final List<ElementCheck> rows = verificationOrder(<ElementCheck>[
      for (final Check c in slabClauseChecks(d, elementId: 'S1'))
        ElementCheck(elementId: 'S1', elementName: 'بلاطة S1', elementKey: 'Slab {0}', elementCode: 'S1', check: c),
    ]);
    await tester.binding.setSurfaceSize(const Size(390, 1500));
    await tester.pumpWidget(_host(
      ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('التحقق · ${rows.length} صف، اللي فشل الأول',
              style: const TextStyle(fontSize: 14, color: Colors.white)),
          const SizedBox(height: 12),
          VerificationList(rows: rows.take(4).toList()),
        ],
      ),
      isAr: true,
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(ListView).first,
        matchesGoldenFile('goldens/verification_tab_ar_full_1.png'));

    await tester.pumpWidget(_host(
      ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('التحقق · بقية الصفوف',
              style: const TextStyle(fontSize: 14, color: Colors.white)),
          const SizedBox(height: 12),
          VerificationList(rows: rows.skip(4).toList()),
        ],
      ),
      isAr: true,
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(ListView).first,
        matchesGoldenFile('goldens/verification_tab_ar_full_2.png'));
  }, tags: 'golden');

  testWidgets('the source line says the clause once, and the page in its own isolate',
      (WidgetTester tester) async {
    // Field moved: the source line under a row. The row's own name already says
    // the clause, so the line under it says the book and the page and nothing
    // twice. The page is isolated where it sits: a hyphen between two digits is
    // neutral, so "6-7" in an Arabic paragraph printed "7-6" as soon as the
    // Latin clause that used to anchor the line was gone.
    useLanguageForSession('ar');
    final TwoWayDesign d = designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 5.0,
      wuKnm2: 12.0,
      wDeadKnm2: 6.0,
      wLiveKnm2: 2.0,
      fcu: 25,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
      thicknessOverrideMm: 180,
    )!;
    final Check top = slabClauseChecks(d, elementId: 'S1')
        .firstWhere((Check c) => c.id == 'top_mesh_short');
    await tester.binding.setSurfaceSize(const Size(390, 340));
    await tester.pumpWidget(_host(Column(children: <Widget>[
      CheckTile(
        row: ElementCheck(elementId: 'S1', elementName: 'بلاطة S1', elementKey: 'Slab {0}', elementCode: 'S1', check: top),
      ),
    ]), isAr: true));
    await tester.pumpAndSettle();
    final List<String> lines = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text t) => t.data ?? '')
        .toList();
    final String source =
        lines.firstWhere((String l) => l.contains('ECP 203-2025'));
    expect(source, isNot(contains('item 9')),
        reason: 'the name already says the clause');
    expect(source, isNot(contains('6-2-1-2-3')),
        reason: 'the clause is in the row name, not twice');
    expect(source, contains('\u20666-7\u2069'),
        reason: 'the page in its own isolate, so it cannot read backwards');
  });

  testWidgets('the page opens, and says why when there is no project',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    // The app the engineer runs is Arabic, and the page prints the dictionary's
    // words. A host left in English was a page saying "no project is open" and
    // a finder looking for «مفيش مشروع مفتوح»: the test was reading a language
    // the app never opens in.
    await tester.pumpWidget(_host(const VerificationScreen(), isAr: true));
    await tester.pumpAndSettle();
    expect(find.textContaining('التحقق'), findsWidgets);
    // The state, and what he does about it. An empty page that says only that
    // it is empty leaves him to guess whether the app is broken or he has not
    // opened anything.
    expect(find.textContaining('مفيش مشروع مفتوح'), findsOneWidget);
    expect(
      find.textContaining('افتح مشروع أو اعمل واحد'),
      findsOneWidget,
      reason: 'the page says what to do about it, not only that it is empty',
    );
  });

  test('the third state - a project whose design has not run - says why and '
      'what to do', () {
    // The state no small fixture reaches: it needs a project with a grid whose
    // element designs have produced nothing. The decision is a function so the
    // three states are all covered, and each is held to two lines: the reason,
    // and the step that fixes it.
    useLanguageForSession('ar');
    final ({String? why, String? next, String? nav}) third = verificationEmpty(
      hasProject: true,
      hasModel: true,
      hasRows: false,
    );
    expect(third.why, isNotNull);
    expect(third.why, contains('مفيش تصميم'));
    expect(third.next, isNotNull);
    expect(third.next, contains('شغل تصميمه'));
    // A page with rows says nothing: the two lines are for the empty page, and
    // a reason printed over a list of rows is a page contradicting itself.
    final ({String? why, String? next, String? nav}) full = verificationEmpty(
      hasProject: true,
      hasModel: true,
      hasRows: true,
    );
    expect(full.why, isNull);
    expect(full.next, isNull);
  });

  test('every empty state has two lines: the reason, and the step', () {
    useLanguageForSession('ar');
    for (final (bool p, bool m) in <(bool, bool)>[(false, false), (true, false)]) {
      final ({String? why, String? next, String? nav}) e =
          verificationEmpty(hasProject: p, hasModel: m, hasRows: false);
      expect(e.why, isNotNull, reason: 'project=$p model=$m has a reason');
      expect(e.next, isNotNull,
          reason: 'project=$p model=$m says what to do, not only what is wrong');
      expect(e.next, isNot(equals(e.why)));
    }
  });

  testWidgets('a project with no grid says so, and what to enter',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    final AppState s = AppState(isAr: true, webFonts: false)
      ..openProject(Project(name: 'no grid yet'));
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(const VerificationScreen(), state: s));
    await tester.pumpAndSettle();
    expect(find.textContaining('الشبكة'), findsOneWidget);
    expect(
      find.textContaining('ادخل البحور'),
      findsOneWidget,
      reason: 'the page names the input that is missing, and where it is entered',
    );
  });
}
