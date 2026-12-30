// The four Arabic pages at the phone's width, as pictures.
//
// The bidi isolation pass wrapped 463 dictionary values in U+2066..U+2069. No
// guard proves that a mixed line - a clause number or a unit inside an Arabic
// sentence - still reads in the order a person reads it. These four pictures
// are the check: slab, beam, column, walls, at 360, in Arabic.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

Project _building() => Project(
  name: 'B',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[4, 4],
      'floors': 3,
      'storeyHeights': <double>[3, 3, 3],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

Widget _app(Widget child, Project project) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  s.openProject(project);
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

  Future<void> shoot(WidgetTester tester, String name, Widget page) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(360, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final Project p = _building();
    await tester.pumpWidget(_app(page, p));
    await tester.pumpAndSettle();
    final RenderRepaintBoundary boundary =
        tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey<String>('shot')),
    );
    final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    });
    expect(bytes, isNotNull, reason: 'no pixels for $name');
    try {
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/bidi-360-$name.png').writeAsBytesSync(bytes!);
      // ignore: avoid_print
      print('SHOT /downloads/bidi-360-$name.png');
    } on FileSystemException {
      // A runner without the folder still ran the page.
    }
  }

  testWidgets('slab at 360, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'slab', const SlabScreen());
  });

  testWidgets('beam at 360, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'beam', const BeamsScreen());
  });

  testWidgets('column at 360, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'column', const ColumnsScreen());
  });

  testWidgets('walls at 360, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'walls', const WallsScreen());
  });
}
