// What each routed screen puts on the glass once a project with a building is
// open. One picture per id, and the words the screen printed.
//
// Two fixtures in one run: the building the census has always drawn, and the
// same building with one wall in it. Without the wall every image was a picture
// of «the model holds no wall yet» - sixty-one pictures of a page nobody runs -
// and the screens a wall reaches had none. The run's name is made once, in
// `main`, so both fixtures' pictures carry the same run and the same clock.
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
import 'support/arabic_page_guard.dart';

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
  // The runner clears the failure folder before the file runs, and the
  // comparison then has nowhere to put the picture it differs on: every screen
  // came back as a PathNotFoundException instead of a percentage. The folder is
  // made again here, after that clear and before the first shot.
  setUpAll(() => Directory('test/failures').createSync(recursive: true));
  // The save banner prints the time it saved, so a census run without a
  // fixed clock is a census of the wall clock: every image moved on every run.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  setUpAll(_fonts);

  // The run is named once, here: both fixtures' pictures carry it, so a reader
  // can tell they were drawn by one pass and not by two runs a week apart.
  final CensusRun run = CensusRun.start(widthPx: 360, heightPx: 780);
  tearDownAll(run.finish);

  for (final bool withWall in <bool>[false, true]) {
    testWidgets(
      withWall
          ? 'every routed screen, one building open, a wall in it'
          : 'every routed screen, one building open',
      (WidgetTester t) async {
        final Directory dir = Directory(
            '/tmp/census-projects${withWall ? '-wall' : ''}');
        if (dir.existsSync()) dir.deleteSync(recursive: true);
        dir.createSync(recursive: true);

        t.view.physicalSize = const Size(360, 780);
        t.view.devicePixelRatio = 1.0;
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

        // A picture of a refused wall is a picture of a refusal, not of a
        // designed wall: the design runs first, and the reason it did not is in
        // the failure message when it does not.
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
        // Every screen the census photographs is compared, and a difference is
        // collected rather than thrown: the census exists to photograph the
        // last screen, and a throw at the second one leaves the rest unlooked
        // at. A comparison reports its failure to the binding, so the census's
        // own error listener is lifted for the shot and put back after it.
        final ShotLedger shots = ShotLedger(
          tester: t,
          known: const <String, String>{},
          prefix: folder.substring(0, folder.length - 1),
          log: (String m) => print('CENSUS $m'),
        );
        Future<void> shot(String name) async {
          final void Function(FlutterErrorDetails)? listener = FlutterError.onError;
          FlutterError.onError = previousOnError;
          await shots.shoot(find.byType(AppShell), name);
          FlutterError.onError = listener;
        }

        // The census renders every screen in Arabic, so it can read what the
        // screen says and not only what it looks like. A paragraph of 30
        // characters with no Arabic letter on an Arabic page is a sentence the
        // engineer cannot read, and the guards that watch the translation
        // function never saw it because the sentence is built in a builder and
        // printed directly.
        final List<String> englishOn = <String>[];
        final List<String> clippedOn = <String>[];
        final List<String> unreadOn = <String>[];
        Future<void> readArabic(String id) async {
          // Eight is the floor the guard measured: the thinnest phone page that
        // does read carries 9 Arabic paragraphs at 360x3000, and a page the
        // guard read nothing on passes every scan for the wrong reason.
        // A ListView does not build the last card, and the last card is where
          // the defect sat on the crossing-beams page: the page is laid out
          // tall for the scan, and put back to the size the picture is taken at
          // before the shot.
          t.view.physicalSize = const Size(360, 3000);
          await t.pump();
          await t.pump(const Duration(milliseconds: 250));
          final int arabic = find
              .byType(RichText)
              .evaluate()
              .map((Element e) => (e.widget as RichText).text.toPlainText())
              .where((String p) => RegExp(r'[\u0600-\u06FF]').hasMatch(p))
              .length;
          if (arabic < 8) {
            unreadOn.add('$id: the guard read $arabic Arabic paragraphs');
            print('CENSUS UNREAD $id: $arabic');
          }
          for (final String sentence in englishParagraphsOn(t)) {
            englishOn.add('$id: $sentence');
            print('CENSUS ENGLISH $id: $sentence');
          }
          for (final String cut in clippedParagraphs(t)) {
            clippedOn.add('$id: $cut');
            print('CENSUS CLIPPED $id: $cut');
          }
          t.view.physicalSize = const Size(360, 780);
          await t.pump();
          await t.pump(const Duration(milliseconds: 150));
        }
        final List<String> ids = Nav.all.map((NavItem i) => i.id).toList();
        print('CENSUS gaps=${state.modelGaps} model=${state.model != null} '
            'ids=${ids.length} wall=$withWall');
        for (final String id in ids) {
          screenId = id;
          state.setNav(id);
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          await realWait(3);
          final List<String> texts = find
              .descendant(of: find.byType(AppShell), matching: find.byType(Text))
              .evaluate()
              .map((Element e) => (e.widget as Text).data ?? '')
              .where((String s) => s.trim().isNotEmpty)
              .toList();
          final bool refusal = texts.any((String s) =>
              s.contains('ناقص') ||
              s.contains('مش مدخل') ||
              s.contains('لسه مفيش') ||
              s.contains('مفيش مشروع') ||
              s.contains('مش محسوب') ||
              s.contains('No project') ||
              s.contains('missing'));
          final List<String> numbers = texts
              .where((String s) => RegExp(r'\d').hasMatch(s))
              .take(4)
              .toList();
          print('CENSUS $id refusal=$refusal texts=${texts.length} '
              'first=${texts.take(6).join(" | ")} numbers=$numbers');
          await _waitLoaded(t, id);
          await readArabic(id);
          await shot(id);
        }

        // The end case, chosen on the page, then what follows it.
        screenId = 'columns';
        state.setNav('columns');
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await realWait(3);
        await t.tap(find.byKey(const ValueKey<String>('end-case-2')));
        await t.pump();
        await realWait(10);
        await t.pump(const Duration(milliseconds: 300));
        List<String> texts() => find
            .descendant(of: find.byType(AppShell), matching: find.byType(Text))
            .evaluate()
            .map((Element e) => (e.widget as Text).data ?? '')
            .where((String s) => s.trim().isNotEmpty)
            .toList();
        screenId = 'the end case';
        print('AFTER endCase=2 columns: ${texts().take(14).join(" | ")}');
        await _waitLoaded(t, 'the end case');
        await shot('after_endcase_columns');
        for (final String id in <String>['footings', 'checks', 'boq', 'plates']) {
          state.setNav(id);
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          await realWait(4);
          print('AFTER $id: ${texts().take(10).join(" | ")}');
          await _waitLoaded(t, id);
          await shot('after_endcase_$id');
        }

        // The listener comes off before the verdict, or the verdict itself is
        // the next error it catches.
        FlutterError.onError = previousOnError;
        expect(
          <String>[...englishOn, ...clippedOn, ...unreadOn],
          isEmpty,
          reason: 'an Arabic screen printed English, cut a paragraph, or was '
              'not read at all:\n${<String>[...englishOn, ...clippedOn, ...unreadOn].join('\n')}',
        );
        shots.report();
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
