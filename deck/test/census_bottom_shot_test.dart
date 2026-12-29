// The bottom of every routed screen: the same two projects the census opens,
// the same 360-wide glass, scrolled to the end of its content before the
// picture. One file per id, `<id>_bottom.png`, beside the census's own
// pictures - and, for the building with a wall, under `census/wall/`.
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

/// A screenshot taken while the screen is still loading is a screenshot of the
/// loading state, and a census of loading states says nothing about the screens.
/// This is the guard, not the discipline: `projects.png` was once a spinner.
/// Wait until nothing on the screen is still loading, then prove it.
///
/// The wait is bounded: a screen that never stops spinning fails the census
/// instead of hanging it, and the message says which screen.
Future<void> _waitLoaded(WidgetTester t, String id, {int rounds = 40}) async {
  for (int i = 0; i < rounds; i++) {
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await t.pump(const Duration(milliseconds: 20));
  }
  _noLoading(t, id);
}

void _noLoading(WidgetTester t, String id) {
  expect(
    find.byType(CircularProgressIndicator),
    findsNothing,
    reason: 'the census caught "$id" while it was still loading: a picture of '
        'the loading state is not a picture of the screen',
  );
}

void main() {
  // The save banner prints the time it saved, so a census run without a
  // fixed clock is a census of the wall clock: every image moved on every run.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  setUpAll(_fonts);

  // One run for both fixtures: the same name, the same clock, the same commit.
  final CensusRun run = CensusRun.start(widthPx: 360, heightPx: 2000);
  tearDownAll(run.finish);

  for (final bool withWall in <bool>[false, true]) {
    testWidgets(
      withWall
          ? 'every routed screen to its last line, a wall in the building'
          : 'every routed screen to its last line',
      (WidgetTester t) async {
        final Directory dir =
            Directory('/tmp/census-bottom-projects${withWall ? '-wall' : ''}');
        if (dir.existsSync()) dir.deleteSync(recursive: true);
        dir.createSync(recursive: true);

        // A glass tall enough to hold the whole page: the picture is the
        // screen's last line because nothing is scrolled away, not because it
        // was dragged to an extent the previous screen left behind.
        t.view.physicalSize = const Size(720, 4000);
        t.view.devicePixelRatio = 2.0;
        addTearDown(t.view.reset);

        final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
        final AppState state = AppState(
            isAr: true,
            themeMode: ThemeMode.light,
            webFonts: false,
            store: store);
        addTearDown(state.dispose);

        late Project project;
        await t.runAsync(() async {
          project = await censusProject(state, store: store, withWall: withWall);
        });
        if (withWall) {
          final List<String> refusals = censusWallRefusals(project);
          expect(
            refusals,
            isEmpty,
            reason: 'the wall was refused at the fixture: '
                '${refusals.join(' · ')}',
          );
        }

        await t.pumpWidget(AppScope(
          state: state,
          child: MaterialApp(
            theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
            debugShowCheckedModeBanner: false,
            // The direction the app actually runs in. Without it MaterialApp
            // takes its direction from a locale this test never sets, so every
            // Arabic census image was drawn left-to-right: the words were right
            // and the order was not, and a picture of an app nobody runs is not
            // a census.
            builder: (BuildContext context, Widget? child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const AppShell(),
          ),
        ));
        await t.pump(const Duration(milliseconds: 400));

        Future<void> realWait([int rounds = 6]) async {
          for (int i = 0; i < rounds; i++) {
            await t.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 25)));
            await t.pump(const Duration(milliseconds: 20));
          }
        }

        // Measured, not assumed: the page the census photographs has to be the
        // page the app draws, and the app draws Arabic right-to-left.
        expect(
          Directionality.of(t.element(find.byType(AppShell).first)),
          TextDirection.rtl,
          reason: 'the census is drawing the app in the wrong direction',
        );

        final String folder = withWall ? 'census/wall/' : 'census/';
        // The framework fails a test at the first exception a screen throws,
        // and a census that stops at screen two has photographed two screens.
        // So the census listens instead: every error is named with the screen
        // that threw it, the pass goes on to the last screen, and the list is
        // the failure at the end. Nothing is hidden - a red census names the
        // screen, the message and the line.
        String screenId = 'start-up';
        final List<String> thrown = <String>[];
        final void Function(FlutterErrorDetails)? previousOnError = FlutterError.onError;
        FlutterError.onError = (FlutterErrorDetails details) {
          final String line = details.exceptionAsString().split('\n').first.trim();
          thrown.add('$screenId: $line');
          print('CENSUS $screenId threw $line');
        };
        addTearDown(() => FlutterError.onError = previousOnError);
        final List<String> ids = Nav.all.map((NavItem i) => i.id).toList();
        for (final String id in ids) {
          screenId = id;
          state.setNav(id);
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          await realWait(4);
          await t.pump(const Duration(milliseconds: 120));
          await realWait(2);
          await _waitLoaded(t, id);
          await expectLater(find.byType(AppShell),
              matchesGoldenFile('$folder${id}_bottom.png'));
        }

        // The listener comes off before the verdict, or the verdict itself is
        // the next error it catches.
        FlutterError.onError = previousOnError;
        expect(
          thrown,
          isEmpty,
          reason: 'these screens threw while the census drew them:\n'
              '${thrown.join('\n')}',
        );
      },
    );
  }
}
