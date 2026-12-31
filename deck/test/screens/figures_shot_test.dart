// Every element screen that owes a figure, shot at 360 wide on a phone in
// Arabic, with a project whose numbers the engines can actually design from.
//
// The census project carries no bearing capacity and no column ends, so half of
// these pages refuse before they can draw anything - a picture of a refusal
// proves nothing about a drawing. This one states the numbers the pages ask for
// and then photographs what is on the glass.
//
//   flutter test test/screens/figures_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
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
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

/// The building every page here designs on: five floors on a 2x2 grid, the
/// column ends stated (without them there is no effective length and no
/// design), the bearing capacity entered, and the stair placed on the grid.
Project _project() => Project(
  name: 'مبنى سكني نموذجي',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5,
      'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'stairI': 1,
      'stairJ': 0,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.5,
      'plaster': 0.5,
      'partitions': 1.0,
      'extra': 0.5,
      'roofFinishes': 1.5,
      'live': 2.0,
      'roofLive': 1.5,
    },
    'slab': <String, dynamic>{
      'fcu': 30,
      'fy': 420,
      'cover': 25,
      'barDia': 12,
      'thickness': 140,
      'spanM': 5,
      'otherSpanM': 6,
      'wu': 12.5,
    },
    'soil': <String, dynamic>{
      'bearing': 250,
    },
    // The footings page reads its own module, not the soil card's: the founding
    // depth, the cover it is designed with and the two densities are its
    // numbers, and without them the page refuses before it draws.
    'footings': <String, dynamic>{
      'foundingDepth': 1.5,
      'cover': 75,
      'fcu': 30,
      'fy': 400,
      'serviceRatio': 1.4,
      'soilDensity': 18,
      'concreteDensity': 25,
    },
    'cover': <String, dynamic>{'crackSection': 'second'},
    'stair': <String, dynamic>{'landingSupport': 'beam'},
  },
);

final GlobalKey shot = GlobalKey();

void main() {
  setUpAll(_fonts);

  const List<String> ids = <String>[
    'columns',
    'footings',
    'stair',
    'portal_frame',
    'slab',
    'flat_slab',
    'beams',
    'plates',
    'tank',
    'boq',
    'model3d',
    'modules',
  ];

  testWidgets('the element pages, 360 wide, Arabic, on a designable project',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 4800);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
    );
    addTearDown(state.dispose);
    state.openProject(_project());
    state.navId = ids.first;

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        builder: (BuildContext c, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(key: shot, child: const AppShell()),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));

    final Set<String> silent = <String>{};
    // Pages that throw while they pump. Named, not swallowed: a page that
    // throws is a page somebody has to open, and a test that dies on the first
    // one hides the eleven behind it.
    final Set<String> noisy = <String>{};
    for (final String id in ids) {
      state.setNav(id);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      final List<String> texts = find
          .descendant(of: find.byType(AppShell), matching: find.byType(Text))
          .evaluate()
          .map((Element e) => (e.widget as Text).data ?? '')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      print('FIGURE $id drawn=${_draws(t)} texts=${texts.length} '
          'first=${texts.take(8).join(" | ")}');
      // The question this file answers: does the page draw, and does its text
      // arrive. A page that renders an empty card passes a picture and fails
      // here.
      Object? thrown = t.takeException();
      while (thrown != null) {
        noisy.add(id);
        print('THROWN $id: $thrown');
        thrown = t.takeException();
      }
      expect(texts, isNotEmpty, reason: 'the $id page prints nothing');
      if (!_draws(t)) silent.add(id);
      await savePng(t, shot, id);
    }
    // The pages that print a screen and draw nothing. The list may only
    // shrink: a page added here is a page whose drawing was never mounted, and
    // a page that starts drawing has to leave it.
    expect(silent, <String>{'stair'},
        reason: 'a page that draws nothing is a page with no figure on it');
    // A page that throws on every frame is a page nobody opened. The list is
    // empty and stays empty: the columns page used to throw here, and a test
    // that tolerates a page in this set is a test that keeps a broken page
    // green.
    expect(noisy, isEmpty,
        reason: 'a page that throws on every frame is a page nobody opened');
  });
}

/// Whether anything on the glass is a painter: the question this file exists to
/// answer per screen.
bool _draws(WidgetTester t) {
  final Finder paints = find.byWidgetPredicate(
    (Widget w) => w is CustomPaint && w.painter != null,
  );
  return paints.evaluate().isNotEmpty;
}
