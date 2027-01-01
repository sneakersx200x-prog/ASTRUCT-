// Every screen, scrolled to its bottom, one picture per viewport.
//
// The census photographs the first viewport of each screen, and the defects a
// reader reports are almost never there: a tooltip over a card, a number
// printed twice, a line cut short - all of them live below the fold. This pass
// exists so a claim about a screen is made against a picture of the whole
// screen and not of its first 780 pixels.
//
// The slices are named `<screen>_s0`, `<screen>_s1`, ... and written into the
// census run folder, so a before and an after are two runs of the same code
// with the same names.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

import 'support/census_project.dart';
import 'support/census_run.dart';
import 'support/shot_ledger.dart';

Future<void> _fonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(
        ByteData.sublistView(File(e.value).readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(
            ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

/// The screens this pass walks. The three reported defects were seen on pages
/// that print numbers and sentences, so those are all here.
const List<String> kScreens = <String>[
  'inputs',
  'slab',
  'beams',
  'columns',
  'footings',
  'walls',
  'loads',
  'mix',
  'checks',
  'boq',
  'plates',
];

void main() {
  setUpAll(() => Directory('test/failures').createSync(recursive: true));
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);
  setUpAll(_fonts);

  final CensusRun run = CensusRun.start(widthPx: 360, heightPx: 780);
  tearDownAll(run.finish);

  testWidgets('every screen, in viewport slices, to its bottom',
      (WidgetTester t) async {
    final Directory dir = Directory('/tmp/scroll-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state =
        AppState(isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
    addTearDown(state.dispose);

    await t.runAsync(() async {
      await censusProject(state, store: store, withWall: true);
    });

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const AppShell(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));

    Future<void> settle([int rounds = 6]) async {
      for (int i = 0; i < rounds; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    final List<String> thrown = <String>[];
    final void Function(FlutterErrorDetails)? previousOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails d) =>
        thrown.add(d.exceptionAsString().split('\n').first.trim());
    addTearDown(() => FlutterError.onError = previousOnError);

    final ShotLedger shots = ShotLedger(
      tester: t,
      known: const <String, String>{},
      prefix: 'scroll',
      log: (String m) => print('SCROLL $m'),
    );

    for (final String id in kScreens) {
      state.setNav(id);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await settle(4);

      // The scrollable this screen actually scrolls. A screen with none is one
      // viewport and says so rather than pretending to have a second slice.
      final Finder scrollable = find.byType(Scrollable);
      if (scrollable.evaluate().isEmpty) {
        print('SCROLL $id has no scrollable: one viewport');
        await shots.shoot(find.byType(AppShell), '${id}_s0');
        continue;
      }

      double position() {
        final ScrollableState s = t.state<ScrollableState>(scrollable.first);
        return s.position.pixels;
      }

      int step = 0;
      while (step < 12) {
        await shots.shoot(find.byType(AppShell), '${id}_s$step');
        final double before = position();
        await t.drag(scrollable.first, const Offset(0, -620));
        await t.pump();
        await settle(2);
        final double after = position();
        print('SCROLL $id step=$step from=${before.toStringAsFixed(0)} '
            'to=${after.toStringAsFixed(0)}');
        if ((after - before).abs() < 1) break;
        step++;
      }
    }

    for (final String e in thrown) {
      print('SCROLL THREW $e');
    }
  });
}
