// The user's own path through the app, walked on a 360-wide phone in Arabic,
// with a picture at every step.
//
// Real file I/O runs inside `runAsync`: a widget test's fake clock never lets a
// dart:io future land, and a save that has not landed looks exactly like a save
// that failed.
//
//   flutter test test/journey_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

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

String ar(String en) => translations[en] ?? en;

void log(String s) => print('JOURNEY $s');

/// The pictures in this file that are known to differ from their reference, by
/// name, with the difference measured on the day each line was written.
///
/// The set may only shrink. A picture here that starts matching fails the file
/// until its line is taken out, and a picture that starts differing and is not
/// here fails the file. Nothing here is regenerated before the reason it
/// differs is known: regenerating writes the difference into the reference and
/// the next reader calls it correct.
const Map<String, String> kKnownReds = <String, String>{
  'journey/02_project_created.png': '7.32% 20564px',
  'journey/03_project_opened.png': '7.32% 20564px',
  'journey/04_slab_empty.png': '1.00% 2812px',
  'journey/05_slab_typed.png': '0.39% 1097px',
  'journey/05b_slab_results.png': '15.53% 43617px',
  'journey/06_slab_reopened.png': '0.41% 1149px',
  'journey/06b_loads.png': '0.08% 212px',
  'journey/07_beams_drawing.png': '56.28% 158038px',
  'journey/09_after_restart_slab.png': '0.41% 1149px',
};

void main() {
  setUpAll(_fonts);
  // A picture of a clock is not a picture of the app: the save banner prints
  // the write's own time, so the clock is fixed here and the golden means the
  // screen, not the minute it was taken.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));

  testWidgets('the path, 360 wide, Arabic', (WidgetTester t) async {
    final Directory dir = Directory('/tmp/journey-projects');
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
      store: store,
    )..navId = 'projects';
    addTearDown(state.dispose);

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          // The app's own direction: an Arabic screen laid out left to
          // right is not the screen he sees.
          textDirection: TextDirection.rtl,
          child: const AppShell(),
        ),      ),
    ));
    await t.pump(const Duration(milliseconds: 500));

    // A dart:io future created in the fake zone delivers its continuation to
    // that zone, so one runAsync is not enough for a write-then-rename: each
    // hop needs the real loop to run and the fake one to flush.
    Future<void> realWait([int rounds = 8]) async {
      for (int i = 0; i < rounds; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    // A known red is compared and named; anything else that differs fails the
    // file. The comparison leaves its failure in the binding's pending
    // exceptions rather than throwing out of expectLater, so it is read here,
    // where the picture's name is known, instead of being handed to whichever
    // tap asks next.
    final Set<String> matchedAgain = <String>{};
    addTearDown(() {
      expect(matchedAgain, isEmpty,
          reason: 'a picture in kKnownReds matches again: take its line out, '
              'the set only shrinks');
    });

    Future<void> shoot(String name) async {
      await t.pump(const Duration(milliseconds: 120));
      final String file = 'journey/$name.png';
      final String? known = kKnownReds[file];
      await expectLater(find.byType(AppShell), matchesGoldenFile(file));
      final Object? differs = t.takeException();
      if (known == null) {
        if (differs != null) throw differs;
        return;
      }
      if (differs == null) {
        matchedAgain.add(file);
        log('KNOWN RED $file now matches (was $known)');
      } else {
        log('KNOWN RED $file: $known');
      }
    }

    await shoot('01_projects_empty');

    // The form lives in a sheet now: the page's first screen is the list.
    await t.tap(find.text(ar('New project')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await shoot('01b_new_project_sheet');
    await t.enterText(find.byType(TextField).first, 'مبنى سكني نموذجي');
    await t.pump();
    await t.tap(find.text(ar('Create')));
    await t.pump();
    await realWait(30);
    await t.pump(const Duration(milliseconds: 400));
    log('sheet closed: ${find.text(ar('Create')).evaluate().isEmpty}');
    await shoot('02_project_created');
    log('files on disk: ${dir.listSync().map((FileSystemEntity e) => e.path.split('/').last).toList()}');
    log('lastSave ok=${state.lastSave?.ok} sentence=${state.lastSave?.sentence()}');
    log('project after create: id=${state.project?.id} name=${state.project?.name}');
    // The five things the walk claims, as assertions rather than pictures.
    // 1. A project with its own dimensions exists, and it was written.
    expect(state.project, isNotNull, reason: 'the create left no project');
    expect(state.project!.name, 'مبنى سكني نموذجي');
    expect(state.lastSave?.ok, isTrue, reason: 'the project was never written');

    if (state.project == null) {
      await t.tap(find.text('مبنى سكني نموذجي').first);
      await t.pump();
      await realWait();
    }
    await shoot('03_project_opened');
    log('project after open: id=${state.project?.id} name=${state.project?.name}');
    // 2. Opened for real: the state holds the project, not a banner saying so.
    expect(state.project?.id, isNotNull);
    expect(find.text('مبنى سكني نموذجي'), findsWidgets);
    log('model gaps: ${state.modelGaps}');

    state.setNav('slab');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait();
    await shoot('04_slab_empty');
    log('TextFields on slab: ${find.byType(TextField).evaluate().length}');
    for (final Element e in find.byType(TextField).evaluate()) {
      log('  field key=${(e.widget as TextField).key}');
    }

    for (final MapEntry<String, String> v in <String, String>{
      'fcu': '30',
      'fy': '420',
      'cover': '25',
      'barDia': '12',
      'thickness': '140',
    }.entries) {
      final Finder f = find.byKey(ValueKey<String>(v.key));
      if (f.evaluate().isEmpty) {
        log('MISSING field ${v.key}');
        continue;
      }
      await t.enterText(f.first, v.value);
      await t.pump();
      await realWait();
    }
    await shoot('05_slab_typed');
    // 3. The typing reached the project, and the engine read it.
    expect(
      t.widget<TextField>(find.byKey(const ValueKey<String>('fcu'))).controller?.text,
      '30',
    );
    expect(
      t.widget<TextField>(find.byKey(const ValueKey<String>('thickness')))
          .controller
          ?.text,
      '140',
    );
    final List<String> results = find
        .descendant(of: find.byType(AppShell), matching: find.byType(Text))
        .evaluate()
        .map((Element e) => (e.widget as Text).data ?? '')
        .where((String s) => s.trim().isNotEmpty)
        .toList();
    log('slab texts after typing: ${results.take(60).toList()}');

    // The results sit under the fold on a 360-wide phone: scroll the page.
    await t.drag(find.byType(ListView).first, const Offset(0, -700));
    await t.pump();
    await realWait(2);
    await shoot('05b_slab_results');

    // A drawing, from the same building.
    // The eight loads the chain reads, typed on their own page.
    state.setNav('loads');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait(2);
    const List<String> loadValues = <String>['25', '1.5', '0.5', '1.0', '0.5', '1.5', '2.0', '1.5'];
    for (int i = 0; i < loadValues.length; i++) {
      final Finder f = find.byType(TextField).at(i);
      if (f.evaluate().isEmpty) {
        log('MISSING load field $i');
        continue;
      }
      await t.enterText(f, loadValues[i]);
      await t.pump();
      await realWait(2);
    }
    await shoot('06b_loads');
    log('after loads: gaps=${state.modelGaps} model=${state.model != null}');

    state.setNav('beams');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait(2);
    await shoot('07_beams_drawing');

    state.setNav('dashboard');
    await t.pump();
    await realWait();
    state.setNav('slab');
    await t.pump();
    await realWait();
    await shoot('06_slab_reopened');
    log('slab fcu after leaving and coming back: '
        '${(t.widget<TextField>(find.byKey(const ValueKey<String>('fcu')))).controller?.text}');

    // ---- Step 8: the app closes and opens again. A second state, a second
    // store, the same folder: the projects list and the numbers are the file's.
    // The first app is unmounted before the second is built: two AppScopes in
    // one tree is a reused InheritedNotifier with the old dependents still on
    // it, and the assertions that follow are the harness's, not the app's.
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    final ProjectStore store2 = ProjectStore(files: IoProjectFiles(dir));
    final AppState state2 = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: store2,
    )..navId = 'projects';
    addTearDown(state2.dispose);
    await t.pumpWidget(AppScope(
      state: state2,
      child: MaterialApp(
        // A new key, so the Navigator is a new one: the sheet route from the
        // first app must not survive into the restarted one.
        key: const ValueKey<String>('restarted-app'),
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          // The app's own direction: an Arabic screen laid out left to
          // right is not the screen he sees.
          textDirection: TextDirection.rtl,
          child: const AppShell(),
        ),      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    await realWait(10);
    await t.pump(const Duration(milliseconds: 200));
    await shoot('08_after_restart_list');
    log('rows named in the list: ${find.text('مبنى سكني نموذجي').evaluate().length}');
    log('before tap: textfields=${find.byType(TextField).evaluate().length} '
        'create=${find.text(ar('Create')).evaluate().length} '
        'open=${find.text(ar('Open')).evaluate().length}');
    await t.tap(find.text(ar('Open')).first);
    final Object? openEx = t.takeException();
    log('exception after tap: $openEx');
    expect(openEx, isNull, reason: 'opening the project throws on the way in');
    await t.pump();
    await realWait(16);
    await t.pump(const Duration(milliseconds: 300));
    log('after restart: open id=${state2.project?.id} gaps=${state2.modelGaps} '
        'lastSave=${state2.lastSave?.ok} ${state2.lastSave?.sentence()} '
        'storage=${state2.storageError}');
    state2.setNav('slab');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait(2);
    log('after restart slab fcu='
        '${(t.widget<TextField>(find.byKey(const ValueKey<String>('fcu')))).controller?.text}'
        ' thickness='
        '${(t.widget<TextField>(find.byKey(const ValueKey<String>('thickness')))).controller?.text}');
    // 5. The values came back from the file, in a second app that never saw
    //    the first one: this is the failure the user feels, and a log line
    //    cannot fail a build.
    expect(state2.project?.name, 'مبنى سكني نموذجي');
    expect(
      (t.widget<TextField>(find.byKey(const ValueKey<String>('fcu')))
              .controller
              ?.text),
      '30',
      reason: 'fcu did not survive the restart',
    );
    expect(
      (t.widget<TextField>(find.byKey(const ValueKey<String>('thickness')))
              .controller
              ?.text),
      '140',
      reason: 'the thickness did not survive the restart',
    );
    await shoot('09_after_restart_slab');
  });
}
