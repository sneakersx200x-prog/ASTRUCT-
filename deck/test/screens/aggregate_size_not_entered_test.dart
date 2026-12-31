// The aggregate size the project does not hold is not a size.
//
// The inputs screen printed "الركام الاسمي 20 مم" on a project where nobody had
// entered one: the 20 came from a call-site default, and the spacing check
// compared against it, so a check passed on a value the engineer never typed.
// A value nobody entered prints as not entered, and the check that needs it is
// not computed, not passed.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

import 'package:astruct/engine/design/aggregate/aggregate_engine.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart' show AggregateType;

Future<void> _pumpInputs(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final state = AppState(webFonts: false, isAr: true)..navId = 'inputs';
  addTearDown(state.dispose);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        builder: (BuildContext c, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('a project with no aggregate size prints no size', (t) async {
    await _pumpInputs(t);
    expect(find.textContaining('فحوص الركام'), findsWidgets);
    // The aggregate card says the size is not entered, and prints no size.
    expect(find.textContaining('الركام الاسمي'), findsNothing);
    expect(
      find.textContaining('المقاس الاسمي للركام مش مدخل'),
      findsWidgets,
    );
    // The cover table prints no cover for a project whose cover inputs are
    // incomplete: the app's opening numbers are not the engineer's.
    expect(find.textContaining('20 مم'), findsNothing);
  });

  _layoutTests();

  test('a size nobody entered passes no check', () {
    const i = AggregateInputs(
      nominalMaxMm: 20,
      kind: AggregateType.carbonate,
      member: AggregateMember.beam,
      smallestFormworkMm: 250,
      clearSpacingMm: 45,
      largestBarMm: 16,
      sizeEntered: false,
    );
    final r = computeAggregate(i);
    expect(r.checks.where((c) => c.state == CheckState.pass), isEmpty);
    expect(r.checks.every((c) => c.state == CheckState.review), isTrue);
  });
}

// The card's own layout: a check's reason is a sentence, and a sentence in a
// column two words wide is not read. It gets the card's width on its own line.
void _layoutTests() {
  testWidgets('the missing-value list is in the reader\'s language', (t) async {
    await _pumpInputs(t);
    // The list itself, not any label that happens to share a word with it: the
    // cover card now names the crack width's own section too, and a finder
    // that matches both proves nothing about either.
    final missing = t.widget<Text>(find.textContaining('ناقص:')).data!;
    expect(missing, contains('فئة التعرض للكربنة'));
    expect(missing, isNot(contains('exposure class')));
  });

  testWidgets('a check reason is laid out across the card', (t) async {
    await _pumpInputs(t);
    final reason = find.textContaining('فمفيش مقاس يتقارن بالحد').first;
    final width = t.getSize(reason).width;
    expect(
      width,
      greaterThan(240),
      reason: 'the reason is squeezed into a column beside the title',
    );
  });

  testWidgets('the cover card names every missing value, cut nowhere', (
    t,
  ) async {
    await _pumpInputs(t);
    final finder = find.textContaining('سمك البلاطة');
    expect(finder, findsOneWidget);
    final para = t.renderObject<RenderParagraph>(
      find.descendant(of: finder, matching: find.byType(RichText)),
    );
    expect(para.didExceedMaxLines, isFalse);
  });
}
