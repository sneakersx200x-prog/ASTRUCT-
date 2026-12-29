// What each routed screen puts on the glass once a project with a building is
// open. One picture per id, and the words the screen printed.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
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

  testWidgets('every routed screen, one building open', (WidgetTester t) async {
    final Directory dir = Directory('/tmp/census-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
        isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
    addTearDown(state.dispose);

    await t.runAsync(() async {
      final (p, _) = await state.createProject(
        'مبنى سكني نموذجي',
        xSpans: <double>[5, 5, 5],
        ySpans: <double>[6, 6],
        floors: 5,
        storeyHeightM: 3.1,
        columnSideM: 0.5,
        beamWidthM: 0.25,
        slabThicknessM: 0.14,
      );
      for (final MapEntry<String, double> v in <String, double>{
        'fcu': 30, 'fy': 420, 'cover': 25, 'barDia': 12, 'thickness': 140,
        'spanM': 5, 'otherSpanM': 6, 'wu': 12.5,
        'shortContinuity': 0, 'longContinuity': 0, 'wDead': 9.0, 'wLive': 2.0,
      }.entries) {
        p.setValue('slab', v.key, v.value);
      }
      for (final MapEntry<String, double> v in <String, double>{
        'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
        'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
      }.entries) {
        p.setValue('loads', v.key, v.value);
      }
      await store.save(p);
    });

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        // The direction the app actually runs in. Without it MaterialApp takes
        // its direction from a locale this test never sets, so every Arabic
        // census image was drawn left-to-right: the words were right and the
        // order was not, and a picture of an app nobody runs is not a census.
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
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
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

    final List<String> ids = Nav.all.map((NavItem i) => i.id).toList();
    print('CENSUS gaps=${state.modelGaps} model=${state.model != null} ids=${ids.length}');
    for (final String id in ids) {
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
    await expectLater(find.byType(AppShell),
          matchesGoldenFile('census/$id.png'));
    }

    // The end case, chosen on the page, then what follows it.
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
    print('AFTER endCase=2 columns: ${texts().take(14).join(" | ")}');
    await _waitLoaded(t, 'the end case');
    await expectLater(find.byType(AppShell),
        matchesGoldenFile('census/after_endcase_columns.png'));
    for (final String id in <String>['footings', 'checks', 'boq', 'plates']) {
      state.setNav(id);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await realWait(4);
      print('AFTER $id: ${texts().take(10).join(" | ")}');
      await _waitLoaded(t, id);
    await expectLater(find.byType(AppShell),
          matchesGoldenFile('census/after_endcase_$id.png'));
    }
  });
}
