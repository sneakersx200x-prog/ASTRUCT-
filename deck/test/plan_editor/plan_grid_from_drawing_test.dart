// The grid comes from the drawing, at the drawing's own corner, and the sheet
// says so.
//
// The columns stand where the grid lines cross and the beams run between them,
// and the grid is the spans. A man who drew his plan had drawn the spans
// already, and the page kept them to itself and then refused every column
// without a word. The numbers are his own distances and his own corner, not one
// of them is invented, a grid he entered is never touched, nothing on his
// drawing moves, and when the page fills it in it says so.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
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

/// A project with everything the model needs except the grid.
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

({double x, double y}) _corner(AppState s) {
  final List<PlanWall> walls = planSourceOf(s.project).walls;
  final double x = walls.map((PlanWall w) => math.min(w.a.dx, w.b.dx)).reduce(math.min);
  final double y = walls.map((PlanWall w) => math.min(w.a.dy, w.b.dy)).reduce(math.min);
  return (x: x, y: y);
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('a drawn room writes the spans and their corner, and says so', (
    WidgetTester tester,
  ) async {
    final AppState s = await _pump(tester);
    expect(s.project!.numbers('model', 'xSpans', const <double>[]), isEmpty);

    await _room(tester);

    expect(s.project!.numbers('model', 'xSpans', const <double>[]), <double>[4.0],
        reason: 'the room he drew is 4.00 across');
    expect(s.project!.numbers('model', 'ySpans', const <double>[]), <double>[3.5]);
    final ({double x, double y}) c = _corner(s);
    expect(s.project!.maybeNumber('plan', 'gridOriginX'), c.x,
        reason: 'the grid comes to his corner, and the drawing does not move');
    expect(s.project!.maybeNumber('plan', 'gridOriginY'), c.y);
    expect(find.byKey(const Key('grid-from-plan')), findsOneWidget,
        reason: 'a page that fills in an input says so on the sheet');

    // A second room does not rewrite a grid that now exists.
    await _room(tester);
    expect(s.project!.numbers('model', 'xSpans', const <double>[]), <double>[4.0],
        reason: 'the grid he has is never touched');
  });

  testWidgets('a column lands on the corner he taps', (WidgetTester tester) async {
    final AppState s = await _pump(tester);
    await _room(tester);
    expect(s.model, isNotNull, reason: 'the grid exists, so the model does');

    await tester.tap(find.byTooltip(tr('Add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Column: tap a crossing')).last);
    await tester.pumpAndSettle();

    final ({double x, double y}) corner = _corner(s);
    final Rect c = tester.getRect(find.byType(PlanCanvas));
    final PlanCanvasPainter p = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint x) => x.painter)
        .whereType<PlanCanvasPainter>()
        .first;
    await tester.tapAt(c.topLeft + p.view.toScreen(Offset(corner.x, corner.y)));
    await tester.pumpAndSettle();

    final Object? cols = s.project!.modules['model']?['columns'];
    expect(cols, isNotNull, reason: 'a column stands on the corner he tapped');
    expect((cols! as List).length, 1);

    await expectLater(find.byType(PlanEditorScreen),
        matchesGoldenFile('goldens/plan_grid_from_drawing.png'));
  });
}
