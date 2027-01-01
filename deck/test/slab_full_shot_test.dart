// The slab page's type, on a 360-wide phone in Arabic: solid, then ribbed.
//
//   flutter test test/slab_type_shot_test.dart --update-goldens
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

void log(String s) => print('SLABTYPE $s');

void main() {
  setUpAll(_fonts);
  // The page prints when it saved ("اتحفظ · 16:05"), so a golden taken on the
  // wall clock is a baseline that fails a minute later. The clock is frozen the
  // way the other shot tests freeze it, and the golden is taken once on it.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  testWidgets('slab type, solid then ribbed, 360 wide, Arabic', (WidgetTester t) async {
    final Directory dir = Directory('/tmp/slabfull-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    t.view.physicalSize = const Size(360, 1500);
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
        // The app wraps every page in this Directionality (lib/app.dart);
        // without it the host draws the Arabic page left to right and the
        // golden is a picture of a page the user never sees.
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const AppShell(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 500));

    Future<void> realWait([int rounds = 8]) async {
      for (int i = 0; i < rounds; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    Future<void> shoot(String name) async {
      await t.pump(const Duration(milliseconds: 120));
      await expectLater(find.byType(AppShell), matchesGoldenFile('slabtype/$name.png'));
    }

    Future<void> type(Map<String, String> v) async {
      for (final MapEntry<String, String> e in v.entries) {
        final Finder f = find.byKey(ValueKey<String>(e.key));
        if (f.evaluate().isEmpty) {
          log('MISSING field ${e.key}');
          continue;
        }
        await t.enterText(f.first, e.value);
        await t.pump();
        await realWait(4);
      }
    }

    await t.tap(find.text(ar('New project')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.enterText(find.byType(TextField).first, 'بلاطة هوردي');
    await t.pump();
    await t.tap(find.text(ar('Create')));
    await t.pump();
    await realWait(30);
    await t.pump(const Duration(milliseconds: 400));
    if (state.project == null) {
      await t.tap(find.text('بلاطة هوردي').first);
      await t.pump();
      await realWait();
    }
    log('project: ${state.project?.name}');

    state.setNav('slab');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait();

    await type(<String, String>{
      'fcu': '30',
      'fy': '420',
      'cover': '25',
      'barDia': '12',
      'thickness': '140',
      'spanM': '4.0',
      'otherSpanM': '5.0',
      'wu': '12.5',
      'wDead': '7.0',
      'wLive': '4.0',
    });
    await t.drag(find.byType(ListView).first, const Offset(0, -520));
    await t.pump();
    await realWait(2);
    
    await t.drag(find.byType(ListView).first, const Offset(0, -380));
    await t.pump();
    await realWait(2);
    
    await t.drag(find.byType(ListView).first, const Offset(0, 380));
    await t.pump();
    await realWait(2);
    log('type chips visible: ${find.byKey(const ValueKey<String>('slab-type-1')).evaluate().length}');
    log('rib fields visible while solid: '
        '${find.byKey(const ValueKey<String>('ribSpacingMm')).evaluate().length}');

    await t.tap(find.byKey(const ValueKey<String>('slab-type-1')));
    await t.pump();
    await realWait(6);
    
    log('rib fields visible while ribbed: '
        '${find.byKey(const ValueKey<String>('ribSpacingMm')).evaluate().length}');
    log("project slab type now: ${state.project?.maybeNumber("slab", "type")}");

    await type(<String, String>{
      'ribSpacingMm': '500',
      'ribWidthMm': '120',
      'toppingMm': '60',
      'ribDepthMm': '300',
    });
    
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await t.pump();
    await realWait(2);
    await shoot('01_ribbed_full_page');
    final List<String> texts = find
        .descendant(of: find.byType(AppShell), matching: find.byType(Text))
        .evaluate()
        .map((Element e) => (e.widget as Text).data ?? '')
        .where((String s) => s.trim().isNotEmpty)
        .toList();
    log('ribbed texts: ${texts.take(80).toList()}');

    await t.scrollUntilVisible(find.text(ar('The section')), 200,
        scrollable: find.byType(Scrollable).first);
    await t.pump();
    await realWait(2);
    

    // The type card sits above the results: scroll back up to it.
    await t.scrollUntilVisible(
      find.byKey(const ValueKey<String>('slab-type-2')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pump();
    await realWait(2);
    await t.tap(find.byKey(const ValueKey<String>('slab-type-2')));
    await t.pump();
    await realWait(6);
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await t.pump();
    await realWait(2);
    
    log('project slab type now: ${state.project?.maybeNumber("slab", "type")}');
  });
}
