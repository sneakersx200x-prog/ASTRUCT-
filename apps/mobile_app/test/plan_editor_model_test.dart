import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_editor_screen.dart';
import 'package:astruct/plan_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_frame.dart';

// The drawing is not a picture beside the model: the columns he puts on the
// sheet are the model's grid. These drive the whole way round, from the Model
// screen, through the drawing sheet, and back to the spans.

Future<void> _pumpModel(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 3400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: PlanScreen()));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 60));
}

/// The way in sits under the grid it is derived from, at the bottom of the plan
/// tab, so it is scrolled to the way a thumb would get there.
Future<void> _scrollTo(WidgetTester tester, String text) async {
  for (var i = 0; i < 12; i++) {
    // The sentence on the screen is the notice plus the grid it derived
    // ("...: 1 x 1, 6.00 x 4.00 m"), so an exact match never found it: the
    // helper dragged twelve times past it, the row was unbuilt at the bottom of
    // the list, and the test read a page the notice had scrolled off.
    if (find.textContaining(text).evaluate().isNotEmpty) return;
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pumpAndSettle();
  }
}

Future<void> _openSheet(WidgetTester tester) async {
  await _scrollTo(tester, 'DRAW THE PLAN');
  await tester.pumpAndSettle();
  await tester.tap(find.text('DRAW THE PLAN'));
  await tester.pumpAndSettle();
  expect(find.byType(PlanEditorScreen), findsOneWidget);
}

Future<void> _tapModel(WidgetTester tester, Offset model) async {
  final rect = tester.getRect(find.byType(PlanCanvas));
  final vp = tester.widget<PlanCanvas>(find.byType(PlanCanvas)).viewport;
  await tester.tapAt(rect.topLeft + vp.toScreen(model));
  await tester.pump();
}

Future<void> _drawColumns(WidgetTester tester, List<Offset> points) async {
  await tester.tap(find.text('COLUMN'));
  await tester.pump();
  for (final p in points) {
    await _tapModel(tester, p);
  }
  await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a drawing made on the sheet sets the model out', (tester) async {
    await _pumpModel(tester);
    await _openSheet(tester);

    // Four columns, one tap each, on a 6 x 4 m grid.
    await _drawColumns(tester, const [
      Offset(0, 0),
      Offset(6, 0),
      Offset(0, 4),
      Offset(6, 4),
    ]);

    // The bays follow the columns as they are drawn: there is no button to
    // press, because a screen that draws one building and designs another until
    // somebody presses it is a screen that designs the wrong building.
    await _scrollTo(tester, 'The bays came from the drawn columns');
    await tester.pumpAndSettle();
    // The page, read the whole way down: the notice sits below the grid it is
    // derived from, and a list builds only what it can see.
    final words = (await screenWords(tester)).join('\n');
    expect(words, contains('The bays came from the drawn columns'));
    // And the way back is there, for when the drawing moved his grid by
    // mistake. It sits with the notice, below the fold, so it is read off the
    // same page rather than through a finder that only sees the built part.
    expect(words, contains('Restore my grid'));

    // The model is now the drawing's grid: 2 x 2 columns on 6 m by 4 m.
    expect(find.text('4 COLUMNS'), findsOneWidget);
  });

  testWidgets('a drawing that is not a grid is reported, not rounded onto one', (
    tester,
  ) async {
    await _pumpModel(tester);
    await _openSheet(tester);

    // The same four columns, and a fifth that sits on neither of the two lines.
    await _drawColumns(tester, const [
      Offset(0, 0),
      Offset(6, 0),
      Offset(0, 4),
      Offset(6, 4),
      Offset(9, 7),
    ]);

    // The column that shares no line is named, and nothing is converted: a
    // drawing is not rounded onto a grid it does not have.
    await _scrollTo(tester, 'is not on a line with any other column');
    await tester.pumpAndSettle();
    final words = (await screenWords(tester)).join('\n');
    expect(words, contains('is not on a line with any other column'));
    expect(words, isNot(contains('The bays came from the drawn columns')));
    expect(words, isNot(contains('Restore my grid')));
  });
}
