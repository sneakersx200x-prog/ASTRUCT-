// Holding a column on the plan opens its own section, drawn from the design.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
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
    // The app wraps every page in this direction (app.dart:64-70). A harness
    // without it photographs a left-to-right page and calls it the Arabic one.
    builder: (BuildContext context, Widget? child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
    home: const Scaffold(body: PlanEditorScreen()),
  ),
);

Project _project() => Project(
  name: 'مبنى',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[4, 4],
      'floors': 3,
      'storeyHeights': <double>[3.1, 3.1, 3.1],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.16,
      'columnBraceX': 1,
      'columnBraceY': 1,
      'braceConditions': true,
      'columnEndCase': 1,
    },
    'loads': <String, dynamic>{
      'gConc': 24.0,
      'finishes': 1.5,
      'plaster': 0.5,
      'partitions': 1.0,
      'extra': 0.5,
      'roofFinishes': 1.5,
      'live': 2.0,
      'roofLive': 1.0,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
    // The cover the design is read with: the exposure section and the two
    // covers the engineer enters. Without them the engine refuses the column
    // design and this page draws no section - which is what these two tests
    // were measuring while they looked like they were measuring a section.
    'cover': <String, dynamic>{
      'aggregateSize': 20,
      'crackSection': 'first',
      'column': 40,
      'beam': 40,
    },
    // No wall on this shot: a wall laid on an axis prints the same length the
    // axis chain already prints, and two equal dimensions on one plan read as
    // one dimension drawn twice.
  },
);

Future<AppState> _pump(WidgetTester tester) async {
  addTearDown(tester.view.reset);
  tester.view.devicePixelRatio = 2.0;
  tester.view.physicalSize = const Size(720, 1600);
  final AppState state = AppState(isAr: true, webFonts: false);
  addTearDown(state.dispose);
  state.openProject(_project());
  await tester.pumpWidget(_app(state));
  await tester.pumpAndSettle();
  return state;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('holding a column opens its own section, with its bars', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);
    final BuildingModel m = state.model!;
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    // The canvas fits the model with room for the two dimension chains, so the
    // crossing is asked for from the same fit the canvas used.
    final PlanView view = PlanView.fitBox(
      canvas.size,
      m.widthM,
      m.depthM,
      pad: 68,
    );
    final Offset corner = view.toScreen(Offset(m.xLines[1], m.yLines[1]));

    await tester.longPressAt(canvas.topLeft + corner);
    await tester.pumpAndSettle();

    // The numbers on the card come from the design, so the test reads them
    // from the design rather than from the picture.
    final ColumnNode node = m.columns.firstWhere(
      (ColumnNode c) => c.i == 1 && c.j == 1,
    );
    expect(
      find.textContaining(node.id),
      findsWidgets,
      reason: 'the card names the column the finger was on',
    );
    expect(
      find.textContaining('Ø'),
      findsWidgets,
      reason: 'the card prints the bar call the design made',
    );

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/member_section_360.png'),
    );
  });

  testWidgets('holding a beam opens its span section, with its bars', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);
    final BuildingModel m = state.model!;
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final PlanView view = PlanView.fitBox(
      canvas.size,
      m.widthM,
      m.depthM,
      pad: 68,
    );
    // Half a bay along the bottom axis: on the beam, clear of the columns at
    // either end, so the press can only be naming the beam.
    final Offset onBeam = view.toScreen(
      Offset((m.xLines[0] + m.xLines[1]) / 2, m.yLines[0]),
    );

    await tester.longPressAt(canvas.topLeft + onBeam);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('mm'),
      findsWidgets,
      reason: 'the card prints the section it drew',
    );

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/beam_section_360.png'),
    );
  });

  testWidgets('a beam on the other axis opens its own line, not the first one', (
    WidgetTester tester,
  ) async {
    final AppState state = await _pump(tester);
    final BuildingModel m = state.model!;
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final PlanView view = PlanView.fitBox(
      canvas.size,
      m.widthM,
      m.depthM,
      pad: 68,
    );
    // Half a bay up the left-hand axis: a beam running along Y, which stands on
    // an X line. The two axes are two different lines, and a card that reads
    // the wrong one draws another beam's steel.
    final Offset onBeam = view.toScreen(
      Offset(m.xLines[0], (m.yLines[0] + m.yLines[1]) / 2),
    );
    await tester.longPressAt(canvas.topLeft + onBeam);
    await tester.pumpAndSettle();

    final BeamLine expected = m.beamLines.firstWhere(
      (BeamLine l) => !l.alongX && l.gridIndex == 0,
    );
    expect(
      find.textContaining(expected.plainName),
      findsWidgets,
      reason: 'the card names the line the finger was on: ${expected.plainName}',
    );
  });
}
