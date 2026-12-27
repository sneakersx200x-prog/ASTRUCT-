@Tags(['golden'])
library;

// A column is one rectangle, at its own size.
//
// The sheet drew a column as a filled square with a second frame around it, and
// the snap marker at its centre was a hollow square: at a node the user saw two
// boxes and asked what the empty one was. One rectangle per column, drawn on the
// drawing's own scale, so a 300 column is half the width of a 600.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/design/tokens.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_doc.dart';
import 'package:astruct/plan_editor/plan_geometry.dart';
import 'package:astruct/project_store.dart';
import 'package:astruct/app_theme.dart';

Widget _sheet(PlanDoc doc, {PlanViewport? viewport}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: appTheme(Brightness.dark),

  builder: (context, child) => SheetScope(
    palette: SheetPalette.dark,
    child: child ?? const SizedBox.shrink(),
  ),
  home: Scaffold(
    body: SizedBox(
      width: 360,
      height: 300,
      child: PlanCanvas(
        doc: doc,
        tool: PlanTool.select,
        viewport:
            viewport ?? const PlanViewport(pxPerM: 40, origin: Offset(30, 250)),
        settings: const SnapSettings(),
        wallThicknessM: 0.25,
        columnSizeM: 0.5,
        onViewport: (_) {},
        onCursor: (_) {},
        onPlace: (_) {},
        onSize: (_) {},
      ),
    ),
  ),
);

Future<void> _loadFonts() async {
  const fonts = {
    'Manrope': 'Manrope.ttf',
    'NotoSansArabic': 'NotoSansArabic-Regular.ttf',
  };
  for (final e in fonts.entries) {
    final file = File('assets/fonts/${e.value}');
    if (!file.existsSync()) continue;
    final loader = FontLoader(e.key)
      ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  late Directory docs;
  late ProjectStore store;
  setUp(() async {
    docs = await Directory.systemTemp.createTemp('astruct-colshape');
    store = ProjectStore(docsRoot: docs);
    AppState.instance.store = store;
  });
  tearDown(() async {
    store.dispose();
    if (await docs.exists()) await docs.delete(recursive: true);
  });

  testWidgets('a small column and a big one, at their own sizes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 900);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final doc = PlanDoc.empty
        .addColumn(const Offset(1, 1), sizeM: 0.3)
        .addColumn(const Offset(4, 1), sizeM: 0.6);

    await tester.pumpWidget(_sheet(doc));
    await tester.pump();

    // The two are drawn at their own sizes: 300 mm is half of 600 mm.
    final vp = const PlanViewport(pxPerM: 40, origin: Offset(30, 250));
    expect(0.3 * vp.pxPerM, closeTo(12, 1e-9));
    expect(0.6 * vp.pxPerM, closeTo(24, 1e-9));

    await expectLater(
      find.byType(PlanCanvas),
      matchesGoldenFile('goldens/zz_column_shape.png'),
    );
  });
}
