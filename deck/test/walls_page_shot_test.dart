// The wall page with a wall in it, drawn for a reader.
//
// The fixture is a project with one wall and its loads entered, because a
// screenshot of an empty page proves nothing: what the page has to show is a
// field that was typed, a check that moved, and the steel the schedule cuts.
//
// Run with --update-goldens to write test/goldens/walls_page_ar.png.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/painters/wall_section_painter.dart';
import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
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
    l.addFont(
      Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())),
    );
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(
          Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())),
        );
      }
    }
    await l.load();
  }
}

/// One wall, its materials, its steel and its loads - the state a project is
/// in after the engineer has entered the card.
Project _fixture() {
  final Project p = Project(name: 'حائط');
  p.modules['slab'] = <String, dynamic>{'fcu': 35.0, 'fy': 400.0};
  // The cover the wall is designed with, and the exposure section it is raised
  // from. The walls design reads it through the one cover reader, so a fixture
  // without it is refused by name ('cover is not entered') and the page has no
  // design to draw: the drawing, the forces and the checks table all vanish
  // together, and the picture is of a refusal card. The two values the other
  // walls fixtures state.
  p.modules['cover'] = <String, dynamic>{'column': 25.0, 'crackSection': 'first'};
  // The building's own loads. Without them a beam line has no design load, and
  // the frame builder refuses the whole building by name rather than solving
  // columns with no beams in it.
  p.modules['loads'] = <String, dynamic>{
    'gConc': 25.0,
    'finishes': 1.995,
    'plaster': 0.4,
    'partitions': 1.0,
    'extra': 0.0,
    'roofFinishes': 2.0,
    'live': 2.0,
    'roofLive': 2.0,
  };
  // The building the model needs: a grid, floors and the three sizes. Without
  // them AppState.model is null and the page can only say the project has no
  // grid.
  p.modules['model'] = <String, dynamic>{
    'xSpans': <double>[4.0, 4.0, 4.0],
    'ySpans': <double>[4.0, 4.0],
    'storeyHeights': <double>[3.0],
    'floors': 1.0,
    'columnSideM': 0.4,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
    'columnEndCase': 1,
    'brace': 'unbraced',
  };
  p.modules['walls'] = <String, dynamic>{
    'rows': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'W1',
        'x0': 0.0,
        'y0': 0.0,
        'x1': 4.0,
        'y1': 0.0,
        't': 200.0,
        'h': 3000.0,
        'level': 0,
      },
    ],
    // The bar the walls are detailed to. The page used to read the config's
    // 16 mm default, so no fixture typed it; it is stated here now, at the same
    // 16 mm, because a number the design reads belongs in the project.
    'dc': 16.0,
    'ka': 0.8,
    'cbd': 0.85,
    'verticalBarMm': 12.0,
    'verticalSpacingMm': 200.0,
    'horizontalBarMm': 12.0,
    'horizontalSpacingMm': 200.0,
    'rhoPct': 0.25,
    // The wall-level design inputs, entered: the clear distance between the
    // slabs, the restraint coefficient of Eq 6-56, the support case and the
    // bracing class. They are choices, so the page asks for them and the rows
    // that need them stay open until they are there.
    'design': <String, dynamic>{
      'W1': <String, dynamic>{
        'lf': 2860.0,
        'k': 1.0,
        'support': 1.0,
        'bracing': 1.0,
      },
    },
    // The loads, entered: a shear the wall passes and the moments beside it.
    'loads': <String, dynamic>{
      'W1': <String, dynamic>{
        'qU': 300.0,
        'pu': 200.0,
        'm2': 150.0,
        'm1': 150.0,
        'seismic': true,
      },
    },
  };
  return p;
}

/// The same wall with the project's own seismic run and no shear typed: the
/// page then prints the share of the storey shear the analysis computed, and
/// the badge has to say so. A badge whose "computed" state was never drawn is a
/// state that breaks the first time a real project reaches it.
Project _fixtureComputed() {
  final Project p = _fixture();
  final Map<String, dynamic> walls =
      (p.modules['walls']! as Map).cast<String, dynamic>();
  final Map<String, dynamic> loads =
      (walls['loads']! as Map).cast<String, dynamic>();
  final Map<String, dynamic> w1 =
      (loads['W1']! as Map).cast<String, dynamic>();
  w1.remove('qU');
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(
      const SeismicInput(
        place: 'القاهرة',
        spectralType: SpectralType.type1,
        soil: SoilClass.c,
        importance: ImportanceGroup.ii,
        use: BuildingUse.residential,
        system: StructuralSystem.bearingWallsRcShearWalls,
        ductility: DuctilityLevel.limited,
        storeys: <SeismicStorey>[
          SeismicStorey(heightM: 3.0, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
        ],
        planLengthM: 12,
        planWidthM: 8,
        regularInPlan: true,
        regularInElevation: true,
        frictionCoefficient: 0.55,
        requiredOverturningFactor: 1.5,
        requiredSlidingFactor: 1.5,
      ),
    ),
  };
  return p;
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('the wall page, Arabic, with the shear the analysis computed', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(900, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
    addTearDown(state.dispose);
    state.openProject(_fixtureComputed());

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(body: WallsScreen()),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));

    // One badge on the card, on the row the analysis writes: «محسوب». The rows
    // that are the engineer's by nature carry none, and the line under the
    // title says so instead.
    expect(find.text('محسوب'), findsOneWidget);
    expect(
      find.text('مكتوب بإيدك'),
      findsNothing,
      reason: 'a badge on every row is a badge nobody reads',
    );
    expect(
      find.textContaining('التحليل بيحسب'),
      findsOneWidget,
      reason: 'the line that turns an absent badge into a stated fact',
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/walls_page_ar_computed.png'),
    );
  });

  testWidgets('the wall page, Arabic, with one wall entered', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(900, 2100);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
    addTearDown(state.dispose);
    final Project proj = _fixture();
    state.openProject(proj);

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(body: WallsScreen()),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/walls_page_ar.png'),
    );
  });

  // The drawing exists and it is a drawing: the page it was mounted on put it in
  // a corner at a fixed height, so most of the card was empty and the two
  // dimensions it carries could not be read without zooming. A picture that is
  // there but unreadable is the defect this measures, and the guard on the
  // reference project cannot see it - that project has no wall in it.
  testWidgets('the wall drawing takes the card and carries its numbers', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(360, 2400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
    addTearDown(state.dispose);
    state.openProject(_fixture());

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(body: WallsScreen()),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));

    final Finder paint = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is WallSectionPainter,
    );
    expect(paint, findsOneWidget, reason: 'the wall page draws its wall');

    final Size drawn = t.getSize(paint);
    expect(drawn.width, greaterThan(230),
        reason: 'a 360 px page leaves the drawing the card, not a corner');
    expect(drawn.height, greaterThan(150),
        reason: 'the face has to be tall enough to read its height on');

    final WallSectionPainter p =
        (t.widget<CustomPaint>(paint)).painter! as WallSectionPainter;
    // The numbers it was drawn for: a drawing with no numbers is not a drawing.
    expect(p.callLabel, contains('Ø'));
    expect(p.thicknessMm, greaterThan(0));
    expect(p.heightMm, greaterThan(0));
    expect(p.coverMm, greaterThan(0));
  });
}
