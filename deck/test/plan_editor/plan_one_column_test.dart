// One column is not a crash.
//
// The plan page runs the column design while it builds, and the design asks the
// model for its beam lines. A grid line with no column on it has no support, so
// it has no beam - and the code read `supports.first` on an empty list and threw
// `Bad state: No element`. One column on a two-by-two grid was enough: the line
// beside the column is empty, and the whole page went down with
// "صفحة الرسم وقفت". The second column of a pair could never be placed, because
// the page had already been replaced by its own failure.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _loadFonts() async {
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

Widget _app(AppState state) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Scaffold(body: PlanEditorScreen()),
      ),
    );

Project _project() {
  final Project p = Project(name: 'جديد');
  p.setValue('model', 'floors', 1);
  p.setValue('model', 'storeyHeights', <double>[3.0]);
  p.setValue('model', 'columnSideM', 0.4);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.15);
  return p;
}

Future<AppState> _pump(WidgetTester tester) async {
  useLanguageForSession('ar');
  addTearDown(tester.view.reset);
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(360, 780);
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(_project());
  await tester.pumpWidget(_app(state));
  await tester.pumpAndSettle();
  return state;
}

Future<void> _room(WidgetTester tester) async {
  await tester.tap(find.byTooltip(tr('Add')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(tr('A whole room')).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('a beam and one column do not take the page down', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    await _room(tester);
    // The grid is generated on his word, not while he draws.
    await tester.tap(find.byTooltip(tr('More tools')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Generate the grid from the drawing')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Generate')).last);
    await tester.pumpAndSettle();

    final Rect c = tester.getRect(find.byType(PlanCanvas));
    PlanCanvasPainter p() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint x) => x.painter)
        .whereType<PlanCanvasPainter>()
        .first;
    final Offset origin = tester.widget<PlanCanvas>(find.byType(PlanCanvas)).gridOrigin;

    // A beam on the span between two grid lines: the state the page crashed in.
    await tester.tap(find.byTooltip(tr('Add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Beam: tap a span')).last);
    await tester.pumpAndSettle();
    await tester.tapAt(c.topLeft + p().view.toScreen(origin + const Offset(2.0, 0)));
    await tester.pumpAndSettle();
    expect(s.project!.modules['model']?['beams'], isNotNull);
    expect(find.text(tr('the drawing page stopped')), findsNothing,
        reason: 'a beam on a line with no column on it is a line with no beam');

    // One column, on one crossing. The line beside it carries no column.
    await tester.tap(find.byTooltip(tr('Add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Column: tap a crossing')).last);
    await tester.pumpAndSettle();
    await tester.tapAt(c.topLeft + p().view.toScreen(origin));
    await tester.pumpAndSettle();

    final Object? cols = s.project!.modules['model']?['columns'];
    expect((cols! as List).length, 1, reason: 'the column lands');
    expect(find.text(tr('the drawing page stopped')), findsNothing,
        reason: 'one column on a two-by-two grid used to stop the page');
  });
}
