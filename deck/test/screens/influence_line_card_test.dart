// خطوط التأثير: the page against the analysis module.
//
// Three claims are held here, and the third is the one that matters: the number
// of load cases on the page must be the envelope's own, so it has to move when
// the load kind moves. A constant that happens to print right is not a
// computation.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/closed_form.dart';
import 'package:astruct/engine/design/analysis/line_envelope.dart';
import 'package:astruct/engine/design/analysis/line_shapes.dart';
import 'package:astruct/engine/design/analysis/line_solver.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/influence_line_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: const Scaffold(
      body: SingleChildScrollView(child: InfluenceLineCard()),
    ),
  ),
);

LineEnvelope _env(LoadKind kind, double kN) => envelopeOf(
  buildShape(LineShapeKind.simple, spanM: 6),
  ShapeLoad(kind: kind, kN: kN),
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the envelope on the page is the module\'s own',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    expect(find.textContaining('Not built yet'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey<String>('il_load')), '10');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('il_run')));
    await tester.pump();

    final LineEnvelope env = _env(LoadKind.uniform, 10);
    expect(find.text('${env.caseCount}'), findsOneWidget,
        reason: 'the case count printed is the envelope\'s');

    final MemberEnvelope m = env.members.first;
    expect(
      find.textContaining('M ${m.minM.toStringAsFixed(1)}'),
      findsOneWidget,
    );

    // The closed form, when the module claims one, and the verdict beside it.
    final ClosedFormCheck? check = closedFormCheck(
      buildShape(LineShapeKind.simple, spanM: 6),
      const ShapeLoad(kind: LoadKind.uniform, kN: 10),
      solveLineModel(buildShape(LineShapeKind.simple, spanM: 6).model),
    );
    if (check == null) {
      expect(find.textContaining('No closed form covers'), findsOneWidget);
    } else {
      expect(find.text(check.expression), findsOneWidget);
      expect(
        find.text(check.agrees ? 'yes' : 'no'),
        findsOneWidget,
        reason: 'the verdict printed is the module\'s, whichever it is',
      );
    }
  });

  testWidgets('the case count moves with the load kind, so it is computed',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey<String>('il_load')), '10');
    await tester.pump();

    // Uniform first.
    await tester.tap(find.byKey(const ValueKey<String>('il_run')));
    await tester.pump();
    final int uniformCases = _env(LoadKind.uniform, 10).caseCount;
    expect(find.text('$uniformCases'), findsOneWidget);

    // Then a point load on the same shape: the module builds a different set of
    // patterns, and the page must say the new number.
    await tester.tap(find.byKey(const ValueKey<String>('il_loadkind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حمل مركّز').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('il_run')));
    await tester.pump();

    final int pointCases = _env(LoadKind.point, 10).caseCount;
    expect(find.text('$pointCases'), findsOneWidget);
    expect(pointCases, isNot(uniformCases),
        reason: 'a point load and a uniform load are different pattern sets; if '
            'the two agree the count is not being computed from the load');
  });

  testWidgets('no span is a sentence, not an envelope', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey<String>('il_span')), '');
    await tester.enterText(find.byKey(const ValueKey<String>('il_load')), '10');
    await tester.tap(find.byKey(const ValueKey<String>('il_run')));
    await tester.pump();

    expect(find.textContaining('the span is not entered'), findsOneWidget);
    expect(find.textContaining('Load cases in the envelope'), findsNothing);
  });
}
