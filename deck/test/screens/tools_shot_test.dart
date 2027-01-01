// The tools tab at the phone's width, in both languages, as pictures.
//
// The tab now carries two things: the reference cases the kernel is held to,
// and the member the engineer types himself. A guard can prove the numbers are
// the kernel's; only the picture says whether the page a reader gets can be
// read at 360, in Arabic, with the symbols in the order they were written.
//
// The pictures are written to /downloads and not compared against a baseline:
// they are evidence for a person, not a golden.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/tools/tools_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

Widget _app(Widget child, bool ar) {
  final AppState s = AppState(webFonts: false, isAr: ar);
  addTearDown(s.dispose);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: ar, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: w!,
      ),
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
    await _load('IBM Plex Sans Arabic Medium', 'assets/fonts/IBMPlexSansArabic-Medium.ttf');
    await _load('Roboto', 'assets/fonts/Inter.ttf');
    await _load('MaterialIcons', 'test/fixtures/fonts/MaterialIcons-Regular.otf');
  });

  /// Pump the tab, let [before] change it, and write the pixels out.
  Future<void> shoot(WidgetTester tester, String name,
      {bool ar = true, Future<void> Function(WidgetTester)? before}) async {
    useLanguageForSession(ar ? 'ar' : 'en');
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(360, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(const ToolsScreen(), ar));
    await tester.pumpAndSettle();
    if (before != null) {
      await before(tester);
      await tester.pumpAndSettle();
    }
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
    // A runner without the folder still ran the page: the picture is evidence
    // for a person, and a CI box that cannot write it is not a failing screen.
    try {
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/$name.png').writeAsBytesSync(bytes!);
      // ignore: avoid_print
      print('SHOT /downloads/$name.png');
    } on FileSystemException {
      // ignore: avoid_print
      print('no folder for $name.png on this runner');
    }
  }

  testWidgets('tools tab, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'tools-after-ar');
  });

  testWidgets('tools tab, English', (WidgetTester tester) async {
    await shoot(tester, 'tools-after-en', ar: false);
  });

  testWidgets('a model with no support, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'tools-after-mechanism-ar', before: (WidgetTester t) async {
      await t.tap(find.widgetWithText(ChoiceChip, 'رولر').first);
    });
  });

  testWidgets('a model with no load, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'tools-after-noload-ar', before: (WidgetTester t) async {
      await t.enterText(find.byKey(const ValueKey<String>('own-member-q')), '');
    });
  });

  testWidgets('a mechanism with no load, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'tools-after-mech-noload-ar', before: (WidgetTester t) async {
      await t.tap(find.widgetWithText(ChoiceChip, 'رولر').first);
      await t.enterText(find.byKey(const ValueKey<String>('own-member-q')), '');
    });
  });

  testWidgets('the reference cases, Arabic', (WidgetTester tester) async {
    await shoot(tester, 'tools-after-cases-ar', before: (WidgetTester t) async {
      await t.tap(find.widgetWithText(ChoiceChip, 'حالات مرجعية'));
    });
  });
}
