// The stair page: the bay is the input, and the numbers follow it.
//
// The page exists because the stair had no reader. Two things have to hold for
// it to be a page and not a drawing: tapping a bay writes it to the project,
// and with no bay marked it prints a dash and says why - never a stair the app
// placed, because a cell the app chose would put a stair he never marked into
// his bill.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/stair/stair_screen.dart';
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

Project _project({int? stairI, int? stairJ, String? landingSupport = 'beam'}) =>
    Project(
  name: 'عبدالرحمن',
  modules: <String, Map<String, dynamic>>{
    'stair': <String, dynamic>{
      if (landingSupport != null) 'landingSupport': landingSupport,
    },
    // The grades the page designs on. Without them the stair page has no
    // concrete and no steel, and the picture it draws is a page with a
    // refusal on it rather than a stair.
    'slab': <String, dynamic>{
      'fcu': 30,
      'fy': 420,
    },
    // The cover module. A project with no cover module at all is a project
    // that has not been started, not one that is missing a cover: the page
    // refuses it, and rightly. The fixture carried none, so the picture it
    // recorded was a drawing the product no longer makes - the golden was
    // green against a project the app cannot design. The fire period and the
    // environment are what a real project holds, and with them the page draws
    // a stair whose cover is the tables' 60 mm.
    'cover': <String, dynamic>{
      'fireHours': 2,
      'aggregate': 'carbonate',
      'prestressed': 'no',
      'exposure': 'carbonation',
      'durabilityCondition': 'chlorides_wet_dry_cycles',
    },
    'model': <String, dynamic>{
      'xSpans': <double>[4, 4],
      'ySpans': <double>[5],
      'floors': 5,
      'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.15,
      if (stairI != null) 'stairI': stairI,
      if (stairJ != null) 'stairJ': stairJ,
    },
  },
);

Widget _page(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: const Scaffold(body: StairScreen()),
  ),
);

void main() {
  setUpAll(() async {
    await _fonts();
    useLanguageForSession('ar');
  });

  testWidgets('with no bay marked the page prints a dash and says why',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();

    expect(find.text('—'), findsOneWidget);
    // The reason, not a stair the app placed.
    expect(state.model!.stairI, isNull);
    expect(state.model!.stairBayM, isNull);
  });

  testWidgets('tapping a bay writes both keys to the project, in one save',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('stair-bay-1-0')));
    await tester.pumpAndSettle();

    expect(state.project!.numberAt(StorageKey.modelStairI), 1);
    expect(state.project!.numberAt(StorageKey.modelStairJ), 0);
    // And the model the rest of the app reads carries it.
    expect(state.model!.stairI, 1);
    expect(state.model!.stairJ, 0);

    // The numbers replace the dash.
    expect(find.text('—'), findsNothing);
  });

  testWidgets('the grid is drawn to one scale: a 4 x 5 bay is 4 to 5 on '
      'screen', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();

    final Size a =
        tester.getSize(find.byKey(const ValueKey<String>('stair-bay-0-0')));
    final Size b =
        tester.getSize(find.byKey(const ValueKey<String>('stair-bay-1-0')));
    // Two bays of the same size, and each one as tall as its own depth.
    expect(a.width, closeTo(b.width, 0.5));
    expect(a.height, closeTo(b.height, 0.5));
    expect(a.height / a.width, closeTo(5.0 / 4.0, 0.02),
        reason: 'the vertical scale is not the horizontal one');
  });

  testWidgets('tapping the support writes it to the project, where the stair '
      'design reads it', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('stair-landing-wall')));
    await tester.pumpAndSettle();

    expect(state.project!.modules['stair']!['landingSupport'], 'wall');
  });

  testWidgets('with no support stated the page prints a dash and the sentence '
      'that names the input', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project(landingSupport: null));
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();

    // The bay is unmarked too, so two dashes: one for the bay and one for the
    // support. The support's carries the input's name, not a zero.
    expect(find.text('—'), findsNWidgets(2));
    expect(
      find.text(tr('the support at the landing level, a beam or a wall')),
      findsOneWidget,
    );
  });

  testWidgets('the marked bay, in Arabic', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    await tester.binding.setSurfaceSize(const Size(390, 1300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project(stairI: 0, stairJ: 0));
    await tester.pumpWidget(_page(state));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/stair_page.png'),
    );
  });
}
