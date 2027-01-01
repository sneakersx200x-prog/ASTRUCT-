// The beam's verdict card: one sentence, derived from the rows it counts.
//
// The card printed the fixed claim "All checks pass" as its name over the count
// of rows that did not pass, so a member with three such rows printed the claim
// directly above the number three. A man reads the big sentence and stops.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/design/beam/beam_checks.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/check_row.dart';
import 'package:flutter/material.dart';
import 'package:astruct/screens/beams/beams_screen.dart';

Check _row(String id, CheckVerdict v) => Check(
  nameKey: 'row $id',
  verdict: v,
  source: const SourceRef.code('4-2-1-2-4'),
  id: id,
);

void main() {
  setUp(() => useLanguageForSession('ar'));

  testWidgets('the card counts the rows the page renders',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 5200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final AppState s = AppState(isAr: true, webFonts: false)
      ..openProject(referenceProject());
    addTearDown(s.dispose);
    await t.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: BeamsScreen()),
      ),
    ));
    await t.pumpAndSettle();
    final List<CheckRow> rows = t.widgetList<CheckRow>(find.byType(CheckRow)).toList();
    final CheckRow card = rows.first;
    // A row that does not apply to this member is not a judgement on it, so it
    // is not counted - the card's three kinds are the three states that are.
    final Set<String> judged = <String>{
      CheckVerdict.fail.label(),
      CheckVerdict.review.label(),
      CheckVerdict.notComputed.label(),
    };
    final int notPass =
        rows.skip(1).where((CheckRow r) => judged.contains(r.verdict)).length;
    final int printed = int.parse(RegExp(r'\d+').firstMatch(card.name)!.group(0)!);
    expect(printed, notPass,
        reason: 'the card says $printed, the page renders $notPass');
    // The one review row on this member moves both the chip and the count.
    expect(rows.any((CheckRow r) => r.verdict == CheckVerdict.review.label()), isTrue);
    expect(card.verdict, CheckVerdict.fail.label());
    expect(card.value, contains(tr(CheckVerdict.review.en)));
  });

  test('every row a pass: the sentence says so', () {
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(<Check>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.pass),
    ]);
    expect(v.verdict, CheckVerdict.pass);
    expect(v.name, 'كل الفحوصات عدّت');
    expect(v.value, contains('2'));
  });

  test('a review and two fails: the sentence counts them by kind', () {
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(<Check>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.fail),
      _row('c', CheckVerdict.fail),
      _row('d', CheckVerdict.review),
    ]);
    expect(v.verdict, CheckVerdict.fail);
    expect(v.name, isNot('كل الفحوصات عدّت'),
        reason: 'the claim may only appear when every row is a pass');
    expect(v.name, contains('3'));
    expect(v.name, contains('4'));
    expect(v.value, contains('2 ${CheckVerdict.fail.label()}'));
    expect(v.value, contains('1 ${CheckVerdict.review.label()}'));
  });

  test('a review on its own is not a pass', () {
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(<Check>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.review),
    ]);
    expect(v.verdict, CheckVerdict.fail);
    expect(v.name, isNot('كل الفحوصات عدّت'));
    expect(v.value, contains('1 ${CheckVerdict.review.label()}'));
    expect(v.value, isNot(contains(CheckVerdict.fail.label())));
  });

  test('the count the card prints is the count the rows produce', () {
    final List<Check> rows = <Check>[
      _row('a', CheckVerdict.pass),
      _row('b', CheckVerdict.review),
      _row('c', CheckVerdict.fail),
      _row('d', CheckVerdict.notComputed),
    ];
    final int counted = beamRowsNotPassing(rows);
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(rows);
    expect(counted, 3);
    expect(v.name, contains('$counted'));
    final int printed = int.parse(RegExp(r'\d+').firstMatch(v.name)!.group(0)!);
    expect(printed, counted);
  });

  test('no rows at all is not a pass', () {
    final ({String name, String value, CheckVerdict verdict}) v =
        beamVerdictFor(const <Check>[]);
    expect(v.verdict, CheckVerdict.notComputed);
    expect(v.name, isNot('كل الفحوصات عدّت'));
  });
}
