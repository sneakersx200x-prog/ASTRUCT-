@Tags(<String>['diagnostic'])
library;

// The choices section of the Inputs screen, in both languages.
//
// The seven raw labels - carbonation, chlorides, seawater, sulphates,
// carbonate, siliceous, medium weight - lived in this section, so this is the
// picture that shows them translated. It writes two files and the reader
// decides; a test that asserts text cannot see a page.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(WidgetTester t, {required bool arabic}) async {
    t.view.physicalSize = const Size(900, 1500);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    currentLanguage = arabic ? 'ar' : 'en';
    addTearDown(() => currentLanguage = 'en');

    final Project p = Project(name: arabic ? 'مشروع' : 'project');
    p.setValue('cover', 'aggregateSize', 20);
    p.setValue('cover', 'aggregate', 'carbonate');
    final AppState state = AppState(isAr: arabic, webFonts: false);
    addTearDown(state.dispose);

    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey<String>('shot'),
        child: AppScope(
          state: state,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(
              Brightness.dark,
              isAr: arabic,
              webFonts: false,
            ),
            builder: (BuildContext context, Widget? child) => Directionality(
              textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            ),
            home: Scaffold(
              body: InputsScreen(
                inputs: ProjectInputs(
                  project: p,
                  beamWidthMm: 250,
                  columnLeastDimensionMm: 300,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));

    // Scroll the choices into the frame: that is the section the labels live in.
    final Finder choices = find.text(arabic ? 'فئة التعرض' : 'Exposure class');
    await t.scrollUntilVisible(choices, 200, scrollable: find.byType(Scrollable).first);
    await t.pump(const Duration(milliseconds: 200));

    final RenderRepaintBoundary boundary =
        t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey<String>('shot')));
    await t.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      final String name = arabic ? 'ar' : 'en';
      File('/downloads/inputs-choices-$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('shot $name ${image.width}x${image.height}');
    });
    await t.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('choices in Arabic', (WidgetTester t) => shoot(t, arabic: true));
  testWidgets('choices in English', (WidgetTester t) => shoot(t, arabic: false));
}
