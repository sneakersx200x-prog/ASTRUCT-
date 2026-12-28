// Every relation the cap's page prints is true of the two numbers beside it.
//
// The same rule the columns page is held to, on the page that prints its rows as
// "required relation available". The shear rows are where a fixed template would
// show first - one row is over its limit and one is inside it - but the test
// reads every row, not the two that were noticed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

String _plain(String s) =>
    s.replaceAll(RegExp('[\u2066-\u2069\u202a-\u202e]'), '');

final RegExp _relation = RegExp(r'^([\d.]+) ([≤>]) ([\d.]+)');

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

/// The cap the shear shot uses: over its limit across the width, inside it
/// along the length, so both signs are on the page at once.
PileCapInput _cap() => PileCapInput(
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
  puKn: 20000,
  pileCount: 9,
  pileCapacityKn: 1500,
);

void main() {
  tearDown(clearLanguageOverride);

  testWidgets('every relation on the cap page is true of its own numbers', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 9000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');
    await tester.pumpWidget(_host(PileCapScreen(initial: _cap())));
    await tester.pumpAndSettle();

    final List<String> lines = find
        .byType(Text)
        .evaluate()
        .map((Element e) => _plain((e.widget as Text).data ?? ''))
        .toList();

    final List<String> bad = <String>[];
    var seen = 0;
    var over = 0;
    for (final String line in lines) {
      final RegExpMatch? m = _relation.firstMatch(line);
      if (m == null) continue;
      seen++;
      final double a = double.parse(m.group(1)!);
      final double b = double.parse(m.group(3)!);
      final String sign = m.group(2)!;
      final bool trueOfNumbers =
          sign == '≤' ? a <= b + 1e-9 : a > b + 1e-9;
      if (!trueOfNumbers) bad.add('$line is false');
      if (sign == '>') over++;
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
    // The page's thirteen rows: every one of them states its relation.
    expect(seen, 13, reason: 'the page prints a relation on each of its rows');
    expect(over, greaterThan(0),
        reason: 'the cap is over its limit somewhere, and the page says so '
            'with the sign that fails');
  });
}
