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

/// The cap the test is about: 5200 long, 4200 wide, and a load the narrow plane
/// cannot carry while the long one still does.
///
/// By hand: the capacity is 0.16 sqrt(30/1.5) = 0.7155 N/mm2. Nine piles put
/// 14000/3 = 4666.7 kN beyond each section. Across the width that is
/// 4666.7e3/(4200 x 1405) = 0.7909, over the limit; across the length it is
/// 4666.7e3/(5200 x 1405) = 0.6387, inside it.
PileCapInput _cap({double puKn = 14000}) => PileCapInput(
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
  columnCentreXMm: 1500,
  columnCentreYMm: 1500,
  puKn: puKn,
  mxKnm: 0,
  myKnm: 0,
);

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

    // A row prints its name, its demand over its capacity, then its verdict.
    expect(lines[ix + 1], '0.8 / 0.7 N/mm²');
    expect(lines[ix + 2], 'تجاوز الحد');
    expect(lines[iy + 1], '0.6 / 0.7 N/mm²');
    expect(lines[iy + 2], 'داخل الحد');

    // Nothing on an Arabic page may print an English sentence. These two have
    // no key in the dictionary, so they are named here rather than translated:
    // the count is what tells a new one from the ones already reported.
    const Set<String> kNoKeyYet = <String>{
      "Every field is the engineer's: the app suggests none",
      'FAIL: a check is over its limit',
    };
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

  // The load the parent named: at 40000 kN the narrow plane is not the only
  // one over, and the engineer sees both refusals on the page instead of
  // hearing about them.
  testWidgets('at the 40000 kN load both planes are refused, on the page', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final PileCapResult result = designPileCap(_cap(puKn: 40000))!;
    for (final String axis in <String>['X', 'Y']) {
      final CapCheck c = result.checks.firstWhere(
        (CapCheck r) => r.name == 'ONE-WAY SHEAR $axis',
      );
      expect(c.verdict, CapVerdict.overLimit, reason: 'axis $axis');
    }

    useLanguageForSession('ar');
    await tester.pumpWidget(_host(PileCapScreen(initial: _cap(puKn: 40000))));
    await tester.pumpAndSettle();

    final List<String> lines = _lines(tester);
    for (final String axis in <String>['X', 'Y']) {
      final int i = lines.indexWhere(
        (String s) => s.startsWith('قص باتجاه واحد $axis'),
      );
      expect(i, isNonNegative, reason: 'the $axis row is on the page');
      expect(lines[i + 2], 'تجاوز الحد', reason: 'the $axis row reads refused');
    }
    clearLanguageOverride();
  });
}
