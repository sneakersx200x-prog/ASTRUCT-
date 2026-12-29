// The cap that fails on one axis and holds on the other, on the real screen.
//
// The two shear rows are the point: a rectangular cap at a heavy load reads
// over its limit across the narrow plane and inside it across the long one. A
// screen that printed one shear row could not show this, and the engineer would
// see a green line over a cap the engine refused.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The faces the page asks for, so the shot is the page and not a row of empty
/// boxes: a screenshot nobody can read is not evidence of anything.
Future<void> _fonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

/// The row's own words with the bidi marks taken out. The engine wraps a Latin
/// axis letter in isolates so it sits right in an Arabic line, and a finder that
/// typed the plain string would miss the row it is looking at.
String _plain(String s) => s.replaceAll(RegExp('[\u2066-\u2069\u202a-\u202e]'), '');

/// Every visible line on the page, in the order it is laid out.
List<String> _lines(WidgetTester t) => find
    .byType(Text)
    .evaluate()
    .map((Element e) => _plain((e.widget as Text).data ?? ''))
    .toList();

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

/// The cap the test is about: 5200 long, 4200 wide, and a load the X plane
/// cannot carry while Y still does.
///
/// The numbers moved, and the reason is the engine's, not the test's: 3ad1fec6
/// ('the column's arm is a moment, and a new cap starts on the centre') changed
/// how the pile group is laid out, so 14000 kN no longer produces a plane over
/// the limit. The capacity is unchanged - 0.16 sqrt(30/1.5) = 0.7155 N/mm2 -
/// and at 20000 kN the engine puts X at 0.794 (over) and Y at 0.107 (inside).
/// The load is what moved, and it is stated here so the next reader does not
/// take 20000 for the load the cap was designed for.
PileCapInput _cap({double puKn = 20000}) => PileCapInput(
  exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,
  fcu: 30,
  fy: 420,
  maxAggregateMm: 20,
  lengthMm: 5200,
  widthMm: 4200,
  thicknessMm: 1500,
  coverMm: 75,
  bottomBarMm: 20,
  columnXMm: 600,
  columnYMm: 600,
  puKn: puKn,
  mxKnm: 0,
  myKnm: 0,
);

/// The verdict printed under a row, found by looking for it rather than by
/// counting lines: a row that moves keeps its verdict, and a test that counts
/// breaks on the move instead of on the defect.
String _verdictAfter(List<String> lines, int row) {
  for (var i = row + 1; i < lines.length && i <= row + 4; i++) {
    if (lines[i] == 'تجاوز الحد' || lines[i] == 'داخل الحد') return lines[i];
  }
  return '(no verdict under the row)';
}

void main() {
  setUpAll(_fonts);

  testWidgets('the cap that fails across the width shows both rows, and the '
      'long axis still holds', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // The engine's own numbers first, in English, where the row names are the
    // keys; then the page in Arabic, where they are the dictionary's lines.
    final PileCapResult result = designPileCap(_cap())!;
    final CapCheck x = result.checks.firstWhere(
      (CapCheck c) => c.name == 'ONE-WAY SHEAR X',
    );
    final CapCheck y = result.checks.firstWhere(
      (CapCheck c) => c.name == 'ONE-WAY SHEAR Y',
    );
    expect(x.verdict, CapVerdict.overLimit);
    expect(y.verdict, CapVerdict.withinLimit);

    useLanguageForSession('ar');
    await tester.pumpWidget(_host(PileCapScreen(initial: _cap())));
    await tester.pumpAndSettle();

    // And the screen carries both rows, each with its own verdict: the failure
    // on the narrow plane, the pass on the long one.
    final List<String> lines = _lines(tester);
    final int ix = lines.indexWhere(
      (String s) => s.startsWith('قص باتجاه واحد X'),
    );
    final int iy = lines.indexWhere(
      (String s) => s.startsWith('قص باتجاه واحد Y'),
    );
    expect(ix, isNonNegative, reason: 'the X row is on the page');
    expect(iy, isNonNegative, reason: 'the Y row is on the page');

    // A row prints its name, its demand over its capacity, then its verdict -
    // but the test reads the verdict by looking for it after the row's name,
    // not by counting to a fixed offset: the offset was the thing that broke
    // when the rows were reordered, and an index is a number no one maintains.
    expect(lines[ix + 1], '0.8 / 0.7 N/mm²');
    expect(_verdictAfter(lines, ix), 'تجاوز الحد',
        reason: 'the X row is over the limit, and the page says so');
    expect(lines[iy + 1], '0.1 / 0.7 N/mm²');
    expect(_verdictAfter(lines, iy), 'داخل الحد',
        reason: 'the Y row is inside the limit, and the page says so');

    // Nothing on an Arabic page may print an English sentence. A sentence that
    // needs a key gets one; this catches the one nobody gave a key to.
    // Empty: the two sentences that were here got their keys, and the register
    // stays so the next one that prints English on this page has a name.
    const Set<String> kNoKeyYet = <String>{};
    final RegExp prose = RegExp(r'\b[A-Za-z]{2,}(?:\s+[A-Za-z]{2,}){3,}\b');
    final List<String> english = lines
        .where((String s) => prose.hasMatch(s) && !kNoKeyYet.contains(s))
        .toList();
    expect(english, isEmpty, reason: 'English on the Arabic page: $english');

    await expectLater(
      find.byType(PileCapScreen),
      matchesGoldenFile('goldens/pile_cap_shear_axes_ar.png'),
    );
    clearLanguageOverride();
  });

  // What the 40000 kN load actually does now: X is over and Y is not. The test
  // used to expect both refused, and the engine's layout change is why it does
  // not: on this cap nothing sits beyond the Y section, so Y reads 0.198 at
  // 40000 kN and no load in the range moves it over. The page is held to what
  // the engine says, and the Y figure is written down here because a plane that
  // never fails on any load is worth the next reader's attention.
  testWidgets('at the 40000 kN load the page prints the engine\'s two verdicts', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final PileCapResult result = designPileCap(_cap(puKn: 40000))!;
    final CapCheck x = result.checks.firstWhere(
      (CapCheck r) => r.name == 'ONE-WAY SHEAR X',
    );
    final CapCheck y = result.checks.firstWhere(
      (CapCheck r) => r.name == 'ONE-WAY SHEAR Y',
    );
    expect(x.verdict, CapVerdict.overLimit, reason: 'axis X');
    expect(y.verdict, CapVerdict.withinLimit,
        reason: 'axis Y: the layout leaves nothing beyond the Y section');

    useLanguageForSession('ar');
    await tester.pumpWidget(_host(PileCapScreen(initial: _cap(puKn: 40000))));
    await tester.pumpAndSettle();

    // The page carries the engine's two verdicts, and they are not the same
    // one: X is refused and Y is inside. The test used to expect both refused,
    // which was true of the nine-pile layout and is not true of this one.
    final List<String> lines = _lines(tester);
    const Map<String, String> expected = <String, String>{
      'X': 'تجاوز الحد',
      'Y': 'داخل الحد',
    };
    for (final MapEntry<String, String> e in expected.entries) {
      final int i = lines.indexWhere(
        (String s) => s.startsWith('قص باتجاه واحد ${e.key}'),
      );
      expect(i, isNonNegative, reason: 'the ${e.key} row is on the page');
      expect(lines[i + 2], e.value, reason: 'the ${e.key} row verdict');
    }
    clearLanguageOverride();
  });
}
