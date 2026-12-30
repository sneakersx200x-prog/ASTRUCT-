// The column tool: a tap on a crossing puts a column there, or takes it away,
// and the project holds the answer - so the 3D and the engine read it too.
//
//   flutter test test/screens/plan_column_tool_shot_test.dart --update-goldens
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
import 'package:astruct/screens/model_3d_screen.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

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
  name: 'أعمدة',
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

  testWidgets('the column tool takes a column off a crossing, and the model '
      'follows', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_host(state, const PlanEditorScreen()));
    await tester.pumpAndSettle();

    final int before = state.model!.columns.length;
    expect(before, 12);

    // The tool, then a tap on the crossing at (1,1).
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('Column: tap a crossing')));
    await tester.pumpAndSettle();

    final BuildingModel m = state.model!;
    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final PlanView view = PlanView.fitBox(canvas.size, m.widthM, m.depthM, pad: 68);
    final Offset crossing = view.toScreen(Offset(m.xLines[1], m.yLines[1]));
    await tester.tapAt(canvas.topLeft + crossing);
    await tester.pumpAndSettle();

    expect(state.model!.columns.length, before - 1,
        reason: 'the column is still in the model: the tap did not reach the project');
    expect(
      state.model!.columns.any((ColumnNode c) => c.i == 1 && c.j == 1),
      isFalse,
    );

    // And the 3D page, on the same project, is the building without it.
    await tester.pumpWidget(_host(state, const Model3DScreen()));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(Model3DScreen),
      matchesGoldenFile('goldens/column_removed_3d_360.png'),
    );
    clearLanguageOverride();
  });
}
