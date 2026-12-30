// The beam tool: a tap on a span takes its beam out, and a second tap puts it
// back. The project holds the answer, so the 3D and the quantities read it too.
//
//   flutter test test/screens/plan_beam_tool_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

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
import 'package:astruct/engine/input/project/storage_keys.dart';

Future<void> _fonts() async {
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

Widget _host(AppState state, Widget page) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(body: page),
  ),
);

Project _project() => Project(
  name: 'كمرات',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.16,
      'columnEndCase': 1,
      'columnBraceX': 1,
      'columnBraceY': 1,
      'braceConditions': true,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.5,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 1.5,
      'live': 2.0,
      'roofLive': 1.5,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
  },
);

void main() {
  setUpAll(_fonts);

  Future<void> open(
    WidgetTester tester,
    AppState state, {
    List<(bool, int, int)>? gaps,
  }) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');
    state.openProject(_project());
    if (gaps != null) {
      state.project!.put(StorageKey.modelBeams, <Map<String, dynamic>>[
        for (final (bool x, int i, int j) in gaps)
          <String, dynamic>{'axis': x ? 'x' : 'y', 'i': i, 'j': j},
      ]);
    }
    await tester.pumpWidget(_host(state, const PlanEditorScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Beam: tap a span')));
    await tester.pumpAndSettle();
  }

  Future<void> tapSpan(WidgetTester tester, AppState state, Offset atM) async {
    final BuildingModel m = state.model!;
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final PlanView view =
        PlanView.fitBox(canvas.size, m.widthM, m.depthM, pad: 68);
    await tester.tapAt(canvas.topLeft + view.toScreen(atM));
    await tester.pumpAndSettle();
  }

  testWidgets('a tap on a span takes its beam out', (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false)..isAr = true;
    addTearDown(state.dispose);
    await open(tester, state);
    expect(state.model!.beamGaps ?? const <(bool, int, int)>[], isEmpty,
        reason: 'a project that has never been edited carries every beam');

    // The middle of the line at y = 6, its middle span.
    await tapSpan(tester, state, const Offset(7.5, 6));

    expect(state.model!.beamGaps, contains((true, 1, 1)),
        reason: 'the span is not in the project: the tap did not reach it');
    expect(
      state.model!.columnsMissingBeam,
      <String>{'col:1,1', 'col:2,1'},
      reason: 'the two columns at the ends of the span it lost',
    );
    final PlanCanvas cv = tester.widget<PlanCanvas>(find.byType(PlanCanvas));
    // ignore: avoid_print
    print('removed: reactions=${cv.columnLoads.length} note=${cv.columnLoadsNote} '
        '${cv.columnLoads}');
    await expectLater(
      find.byType(PlanCanvas),
      matchesGoldenFile('goldens/beam_tool_removed_360.png'),
    );

    // And the same tap again, in the same session, puts it back. The canvas
    // reads DateTime.now() for its double tap, and pump() does not move that
    // clock - so the gap between the two taps is real time, or the second tap
    // is read as a double tap and never reaches the tool.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tapSpan(tester, state, const Offset(7.5, 6));
    expect(state.model!.beamGaps ?? const <(bool, int, int)>[], isEmpty,
        reason: 'the beam did not come back: the second tap did not reach the '
            'tool');
    expect(state.model!.columnsMissingBeam, isEmpty);
    clearLanguageOverride();
  });

  testWidgets('the undo button puts the beam back', (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false)..isAr = true;
    addTearDown(state.dispose);
    await open(tester, state);
    await tapSpan(tester, state, const Offset(7.5, 6));
    expect(state.model!.beamGaps, contains((true, 1, 1)));

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();

    expect(state.model!.beamGaps ?? const <(bool, int, int)>[], isEmpty,
        reason: 'undo did not reach the project: the beam is still gone');
    expect(state.model!.columnsMissingBeam, isEmpty);
    await expectLater(
      find.byType(PlanCanvas),
      matchesGoldenFile('goldens/beam_tool_undo_360.png'),
    );
    clearLanguageOverride();
  });

  testWidgets('a tap on a span that carries none puts the beam back',
      (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false)..isAr = true;
    addTearDown(state.dispose);
    await open(tester, state, gaps: <(bool, int, int)>[(true, 1, 1)]);
    expect(state.model!.beamGaps, contains((true, 1, 1)));

    await tapSpan(tester, state, const Offset(7.5, 6));

    expect(state.model!.beamGaps ?? const <(bool, int, int)>[], isEmpty,
        reason: 'the beam is still missing: the tap did not reach the project');
    expect(state.model!.columnsMissingBeam, isEmpty);
    await expectLater(
      find.byType(PlanCanvas),
      matchesGoldenFile('goldens/beam_tool_restored_360.png'),
    );
    clearLanguageOverride();
  });
}
