// The wind page as a picture, in Arabic, at the phone's width.
//
// A screen can pass every structural test and still be a page nobody can read:
// a strip of three cells that overflows, a drawing whose labels sit on the
// frame, a formula that reverses inside an Arabic line. The picture is the only
// check of that, and it is written where it can be opened and looked at.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/wind_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';
import 'package:astruct/screens/wind/wind_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

/// Cairo, V = 33 m/s: the chapter's own example, which prints q = 0.68.
const WindInputs _stated = WindInputs(
  route: WindRoute.ordinary,
  site: WindSite.cairo,
  terrain: WindTerrain.flat,
  exposure: WindExposure.a,
  heightM: 12,
  lengthM: 20,
  widthM: 15,
  direction: WindDirection.onLongFace,
  buildingKind: WindBuildingKind.rectangular,
  openings: WindOpenings.allFour,
  csEntered: 1.0,
  material: WindStructureMaterial.concrete,
  internalHeightM: 6,
);

/// A project with a building in it: four storeys of 3 m, 30 m by 12 m. The
/// wind page takes the storey levels from the model and not from itself, so the
/// distribution is only drawn when the model has one.
Project _building() => Project(
  name: 'B',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[10, 10, 10],
      'ySpans': <double>[6, 6],
      'floors': 4,
      'storeyHeights': <double>[3, 3, 3, 3],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

Widget _app(Widget child, {Project? project}) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  if (project != null) s.openProject(project);
  addTearDown(s.dispose);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: RepaintBoundary(
        key: const ValueKey<String>('shot'),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _load('Inter', 'assets/fonts/Inter.ttf');
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _load('Roboto', 'assets/fonts/Inter.ttf');
    await _load('MaterialIcons', 'test/fixtures/fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('an empty page, as a picture: the refusals are the page', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(390, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(const WindScreen()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final RenderRepaintBoundary boundary =
        tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey<String>('shot')),
    );
    final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    });
    expect(bytes, isNotNull);
    try {
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/wind-screen-ar-empty.png').writeAsBytesSync(bytes!);
      // ignore: avoid_print
      print('SHOT /downloads/wind-screen-ar-empty.png');
    } on FileSystemException {
      // A runner without the folder still ran the page.
    }
  });

  testWidgets('the page as pictures: the top, and the elevation', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(390, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(const WindScreen(initial: WindPage(inputs: _stated))),
    );
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      final RenderRepaintBoundary boundary =
          tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey<String>('shot')),
      );
      final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
        final ByteData? data = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        return data?.buffer.asUint8List();
      });
      expect(bytes, isNotNull);
      try {
        Directory('/downloads').createSync(recursive: true);
        File('/downloads/$name').writeAsBytesSync(bytes!);
        // ignore: avoid_print
        print('SHOT /downloads/$name');
      } on FileSystemException {
        // A runner without the folder still ran the page.
      }
    }

    await shot('wind-screen-ar-top.png');
    // The chain and the drawing are below the inputs: a picture of the top of
    // the page is not a picture of the numbers the page exists for.
    await tester.drag(find.byType(ListView), const Offset(0, -2600));
    await tester.pumpAndSettle();
    await shot('wind-screen-ar-numbers.png');
  });

  testWidgets('the storeys, as a picture: the force each one carries', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(390, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(
        const WindScreen(initial: WindPage(inputs: _stated)),
        project: _building(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -3200));
    await tester.pumpAndSettle();
    final RenderRepaintBoundary boundary =
        tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey<String>('shot')),
    );
    final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    });
    expect(bytes, isNotNull);
    try {
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/wind-screen-ar-storeys.png').writeAsBytesSync(bytes!);
      // ignore: avoid_print
      print('SHOT /downloads/wind-screen-ar-storeys.png');
    } on FileSystemException {
      // A runner without the folder still ran the page.
    }

  });
}
