// The results board photographed from inside the app: the phone's own frame,
// the app's theme and fonts, an Arabic page and a light theme.
//
// Two states are recorded because they are the two the page can be in: a
// project the engines designed, where the six cards carry the bill's numbers,
// and no project at all, where every card says «مش محسوب» and names what it is
// waiting for. A third is the page's own honesty at a glance: a project with a
// grid but no grades, where the cards have no figure because no design ran.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _loadFonts() async {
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

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};

  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async => held[name] = contents;
}

const MixInputs _mix = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 5,
  sandPercent: 40,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.7,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 2,
  k: 1.64,
  maxWaterCement: 0.5,
  admixturePercent: 0,
);

const MaterialInputs _materials = MaterialInputs(
  openingsPercent: 12,
  externalBrick: BrickType.red25x12x6,
  internalBrick: BrickType.red25x12x6,
  brickWastePercent: 5,
  externalThicknessMm: 250,
  internalThicknessMm: 120,
  wallHeightM: 3.0,
  internalWallLengthPerM2: 0.45,
  plasterThicknessMm: 15,
  floorMortarThicknessMm: 50,
  sandFillThicknessMm: 100,
  masonryMortar: MortarMix.oneToFour,
  plasterMortar: MortarMix.oneToThree,
  mix: _mix,
);

Project _project({bool grades = true}) {
  final Project p = Project(name: 'فيلا ٠٤');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeightM', 3.1);
  if (grades) {
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
  }
  _materials.saveTo(p);
  // Last, because every setValue above stamps the project with the clock: a
  // golden that prints "saved 17:47" fails at 17:48.
  p.modified = DateTime(2026, 12, 27, 16, 57);
  return p;
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(
    WidgetTester t,
    String name, {
    required AppState state,
    Size size = const Size(390, 1180),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    addTearDown(state.dispose);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: Builder(
          builder: (BuildContext context) {
            final AppState s = AppScope.of(context);
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              themeMode: s.themeMode,
              theme: AppTheme.build(Brightness.light, isAr: s.isAr, webFonts: false),
              darkTheme: AppTheme.build(Brightness.dark, isAr: s.isAr, webFonts: false),
              builder: (BuildContext context, Widget? child) => Directionality(
                textDirection: s.isAr ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              ),
              home: const Scaffold(body: SafeArea(child: DashboardScreen())),
            );
          },
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('results, Arabic, light, a project the engines designed', (WidgetTester t) async {
    currentLanguage = 'ar';
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    state.openProject(_project());
    // Tall enough for the whole page: the cards, the ten families, and the
    // bill's own table under them.
    await shoot(t, 'results_ar_light', state: state, size: const Size(390, 2040));
  });

  testWidgets("results, Arabic, light, wide: the bill's whole table", (WidgetTester t) async {
    currentLanguage = 'ar';
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    state.openProject(_project());
    await shoot(t, 'results_ar_light_wide', state: state, size: const Size(940, 1500));
  });

  testWidgets('results, Arabic, light, a grid but no grades', (WidgetTester t) async {
    currentLanguage = 'ar';
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    state.openProject(_project(grades: false));
    await shoot(t, 'results_ar_light_nogrades', state: state);
  });

  testWidgets('results, Arabic, light, no project', (WidgetTester t) async {
    currentLanguage = 'ar';
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    await shoot(t, 'results_ar_light_noproject', state: state, size: const Size(390, 900));
  });
}
