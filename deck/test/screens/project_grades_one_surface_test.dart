// The grade is chosen once and printed once where it is chosen.
//
// He saw 30 three times on one screen and called it a defect, and he was right
// about what he saw even though each of the three was deliberate: the field
// printed the chosen grade beside the chip that already showed it, and the
// review card printed it again. The chips are how a grade is picked and the
// review card is what a review card is for; the field is where a grade outside
// the list gets typed, and it does not print the chip's number a second time.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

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

Finder _fcu() => find.byKey(const ValueKey<String>('project-data-fcu'));

String _fieldText(WidgetTester tester, Finder row) {
  final Iterable<TextField> f =
      tester.widgetList<TextField>(find.descendant(of: row, matching: find.byType(TextField)));
  return f.isEmpty ? '<no field>' : (f.first.controller?.text ?? '');
}

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('a grade on a chip prints on the chip and not again in the field',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final Project p = Project(name: 'p');
    p.setValue('slab', 'fcu', 30);
    await tester.pumpWidget(_host(ProjectDataScreen(
      project: p,
      save: (Project q) async => SaveResult.saved(DateTime.now()),
    )));
    await tester.pump();
    await tester.ensureVisible(_fcu());
    await tester.pumpAndSettle();

    // The chip carries it, and the field is not drawn at all: a blank field
    // beside a lit chip reads as a field nobody filled in.
    expect(find.descendant(of: _fcu(), matching: find.text('30')).evaluate().length, 1,
        reason: 'the chosen grade printed twice inside the field row: once on '
            'the chip and once in the field beside it');
    expect(find.descendant(of: _fcu(), matching: find.byType(TextField)),
        findsNothing,
        reason: 'the field is drawn beside a chip that already holds the grade');

    // The review card still summarizes it: a card that does not repeat the
    // value is not a review card.
    final int onScreen = find.text('30').evaluate().length;
    expect(onScreen, greaterThanOrEqualTo(2),
        reason: 'the review card stopped printing the grade');
  });

  testWidgets('a grade outside the list is typed in the field and shown there',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final Project p = Project(name: 'p');
    p.setValue('slab', 'fcu', 30);
    await tester.pumpWidget(_host(ProjectDataScreen(
      project: p,
      save: (Project q) async => SaveResult.saved(DateTime.now()),
    )));
    await tester.pump();
    await tester.ensureVisible(_fcu());
    await tester.pumpAndSettle();

    // The last chip opens the field.
    await tester.tap(find.descendant(of: _fcu(), matching: find.text(tr('Custom'))));
    await tester.pump();
    expect(find.descendant(of: _fcu(), matching: find.byType(TextField)),
        findsOneWidget,
        reason: 'the custom chip did not open the field');
    await tester.enterText(
        find.descendant(of: _fcu(), matching: find.byType(TextField)), '32');
    await tester.pump();

    expect(p.maybeNumber('slab', 'fcu'), 32);
    expect(_fieldText(tester, _fcu()), '32',
        reason: 'a grade that is not on a chip has to be visible in the field');
  });
}
