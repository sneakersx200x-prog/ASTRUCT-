// The combined footing's plan on its own, at the card's own width: the picture
// main asks for, with the design's numbers on it.
//
//   flutter test test/screens/combined_footing_shot_test.dart
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/combined_footing_sketch_painter.dart';
import 'package:astruct/screens/foundation/combined_footing_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/screen_png.dart';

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

/// Two columns 4.00 m apart on a 2.00 m wide footing, the soil report's
/// 200 kN/m2 and the grades: the four numbers the design refuses without.
Project _project() => Project(
  name: 'قاعدة مشتركة',
  modules: <String, Map<String, dynamic>>{
    'combinedFooting': <String, dynamic>{
      'dead1': 800.0,
      'dead2': 1200.0,
      'spacing': 4000.0,
      'c1x': 400.0,
      'c1y': 600.0,
      'c2x': 400.0,
      'c2y': 600.0,
      'qAll': 200.0,
      'eSoil': 20000.0,
      'fcu': 30.0,
      'fy': 400.0,
      'thickness': 600.0,
      'width': 2000.0,
      'cover': 75.0,
    },
  },
);

final GlobalKey shot = GlobalKey();

void main() {
  setUpAll(_fonts);

  testWidgets('the combined footing draws its plan, 360 wide', (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 6000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: RepaintBoundary(
            key: shot, child: const Scaffold(body: CombinedFootingScreen())),
      ),
    ));
    await t.pumpAndSettle();

    final Finder plan = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is CombinedFootingSketchPainter,
    );
    expect(plan, findsOneWidget,
        reason: 'the combined footing must draw its plan');
    expect(t.takeException(), isNull);

    // The numbers the painter was given, printed before the picture is read:
    // a plan judged by eye alone says nothing about whether it drew the
    // design or a default.
    final CombinedFootingSketchPainter p =
        (t.widget<CustomPaint>(plan).painter! as CombinedFootingSketchPainter);
    // ignore: avoid_print
    print('PAINTER L=${p.lengthMm} B=${p.widthMm} a1=${p.a1Mm} '
        's=${p.spacingMm} c1=${p.c1xMm}x${p.c1yMm} q=${p.qMaxKnm2}/${p.qMinKnm2} '
        'bar=${p.bottomBarMm}@${p.barSpacingMm} n=${p.bars}');
    // ignore: avoid_print
    print('DRAWN ${p.drawnPlan!.width.toStringAsFixed(0)}x'
        '${p.drawnPlan!.height.toStringAsFixed(0)} px');

    final File png = await savePng(t, shot, 'combined_footing_360');
    expect(png.existsSync(), isTrue);
  });

  testWidgets('with nothing entered the two columns are still drawn',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 6000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(Project(
      name: 'فاضي',
      modules: <String, Map<String, dynamic>>{
        'combinedFooting': <String, dynamic>{'spacing': 4000.0},
      },
    ));

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: RepaintBoundary(
            key: shot, child: const Scaffold(body: CombinedFootingScreen())),
      ),
    ));
    await t.pumpAndSettle();

    final Finder plan = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is CombinedFootingSketchPainter,
    );
    expect(plan, findsOneWidget,
        reason: 'the two columns are drawn before the soil report is entered');
    expect(t.takeException(), isNull);
    final CombinedFootingSketchPainter p =
        (t.widget<CustomPaint>(plan).painter! as CombinedFootingSketchPainter);
    expect(p.lengthMm, isNull,
        reason: 'no length is drawn for a footing nobody has sized');
    expect(p.spacingMm, 4000.0);
  });
}
