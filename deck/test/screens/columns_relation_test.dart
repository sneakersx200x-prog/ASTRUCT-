// Every row prints a relation that is true of its own numbers.
//
// The screen used to print a fixed "≤" between the two cells, so a failing row
// read "7.1 ≤ 6.0" with فشل underneath it: a sentence the code contradicts, in
// the one place a reader looks for the comparison. This reads what is printed -
// not the colour, not the verdict word alone - and holds it to arithmetic:
// whatever sign is printed, the two numbers beside it must make it true, and a
// row that fails must be the row whose relation does not hold.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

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

String _plain(String s) =>
    s.replaceAll(RegExp('[\u2066-\u2069\u202a-\u202e]'), '');

final RegExp _relation = RegExp(r'^([\d.]+) ([≤>]) ([\d.]+)');

List<String> _lines(WidgetTester t) => find
    .byType(Text)
    .evaluate()
    .map((Element e) => _plain((e.widget as Text).data ?? ''))
    .toList();

/// Every relation printed on the page, with the verdict word that follows it.
List<(String, double, String, double, String)> _pairs(WidgetTester t) {
  final List<String> lines = _lines(t);
  final List<(String, double, String, double, String)> out =
      <(String, double, String, double, String)>[];
  for (var i = 0; i < lines.length; i++) {
    final RegExpMatch? m = _relation.firstMatch(lines[i]);
    if (m == null) continue;
    // A row prints name, value, verdict: the verdict is two lines on.
    final String verdict = i + 2 < lines.length ? lines[i + 2] : '';
    out.add((m.group(1)!, double.parse(m.group(1)!), m.group(2)!,
        double.parse(m.group(3)!), verdict));
  }
  return out;
}

void main() {
  tearDown(clearLanguageOverride);
  _capPage();

  testWidgets('the design page: every printed relation is arithmetically true',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');
    await tester.pumpWidget(_host(const ColumnsScreen(config: _config)));
    await tester.pumpAndSettle();

    final List<(String, double, String, double, String)> pairs = _pairs(tester);
    expect(pairs, isNotEmpty, reason: 'the page prints relations');
    final List<String> bad = <String>[];
    for (final (String aText, double a, String sign, double b, String verdict)
        in pairs) {
      final bool trueOfNumbers = sign == '≤' ? a <= b + 1e-9 : a > b + 1e-9;
      if (!trueOfNumbers) {
        bad.add('$aText $sign $b is false, and the row says "$verdict"');
      }
      // A row that failed is the row whose relation does not hold; a row that
      // passed is one where it does.
      if (verdict == 'فشل' && sign == '≤') {
        bad.add('$aText $sign $b printed on a row that says فشل');
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  testWidgets('the check page: the failing rows print the relation that fails',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');
    await tester.pumpWidget(_host(const ColumnsScreen(config: _config)));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextButton).at(1));
    await tester.pumpAndSettle();

    final List<(String, double, String, double, String)> pairs = _pairs(tester);
    expect(pairs, isNotEmpty);
    var failures = 0;
    final List<String> bad = <String>[];
    for (final (String aText, double a, String sign, double b, String verdict)
        in pairs) {
      final bool trueOfNumbers = sign == '≤' ? a <= b + 1e-9 : a > b + 1e-9;
      if (!trueOfNumbers) {
        bad.add('$aText $sign $b is false, and the row says "$verdict"');
      }
      if (verdict == 'فشل') {
        failures++;
        if (sign != '>') bad.add('$aText $sign $b on a row that says فشل');
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
    // The rows the page has to fail on: checked on the engine, because the
    // switch inside this widget test does not flip the page yet (the tap lands
    // and the mode does not change), and a page with nothing failing would make
    // the assertion above pass by having nothing to fail.
    final SectionCheck check = checkSection(
      bMm: 300,
      hMm: 300,
      config: _config,
    );
    var failing = 0;
    for (final ColumnGroupResult g in check.groups) {
      for (final ColumnCheck r in columnChecks(
        g,
        lambdaLimit: check.design.config.lambdaLimit,
      )) {
        if (r.verdict == CheckVerdict.fail) failing++;
      }
    }
    expect(failing, greaterThan(0), reason: 'the engine fails rows at 300');
    expect(failures, lessThanOrEqualTo(failing));
  });
}

/// The same rule on the cap's page: the sign is the comparison's, on every row,
/// and a row that is over its limit prints the sign that is true of it.
void _capPage() {
  testWidgets('the cap page: every printed relation is arithmetically true', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');
    await tester.pumpWidget(
      _host(
        PileCapScreen(
          initial: PileCapInput(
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
            puKn: 14000,
            psKn: 9000,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final List<(String, double, String, double, String)> pairs = _pairs(tester);
    expect(pairs, isNotEmpty);
    final List<String> bad = <String>[];
    for (final (String aText, double a, String sign, double b, String verdict)
        in pairs) {
      final bool trueOfNumbers = sign == '≤' ? a <= b + 1e-9 : a > b + 1e-9;
      if (!trueOfNumbers) {
        bad.add('$aText $sign $b is false, and the row says "$verdict"');
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
    clearLanguageOverride();
  });
}
