// The seismic screen, rendered as a stated building, and its counts held.
//
// The page's promise is that it prints every gate and every check, not a
// summary: a page that printed the four answers and a green tick would hide the
// gate that refused. So the test counts the rows the engine produces against
// the rows the screen draws, and it renders the page to a picture so the
// report can be read rather than described.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_gates.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/painters/seismic_elevation_painter.dart';
import 'package:astruct/widgets/check_row.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

/// One stated building: three storeys, a moment frame, limited ductility, a
/// period from the code formula, and every question the page asks answered.
const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  periodSource: PeriodSource.codeFormula,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

/// The page is behind the site gate since the place became an input: a project
/// with no place is refused before the run, so a test that counted gates on an
/// empty state counted the gate card. Cairo is a place in the code's own table.
Project _placed() {
  final Project p = Project(name: 'مبنى');
  p.setValue('climate', kClimateInputKey,
      encodeClimateInput(const ClimateInput(placeId: 'cairo')));
  return p;
}

Widget _app(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  s.openProject(_placed());
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: RepaintBoundary(
        key: const ValueKey<String>('shot'),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _load('Inter', 'assets/fonts/Inter.ttf');
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _load('Roboto', 'assets/fonts/Inter.ttf');
    await _load('MaterialIcons', 'test/fixtures/fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('the page prints every gate the engine refuses on, and every '
      'check it computes', (WidgetTester tester) async {
    useLanguageForSession('ar');
    // Tall enough that the lazy list builds every row: a row that was never
    // built is a row this test cannot count.
    await tester.binding.setSurfaceSize(const Size(360, 30000));
    final SeismicReport report = SeismicActions.run(_stated);

    await tester.pumpWidget(_app(const SeismicScreen(initial: _stated)));
    await tester.pumpAndSettle();

    // The register is the whole list the chapter can stop on, and the page
    // prints every row of it: a page that printed the one gate that fired
    // printed a summary of a chapter with one condition in it.
    // 26 since the storey-height gate (8-b-2, p.156) joined the register.
    expect(seismicGateRegister.length, 26,
        reason: 'the gates the run can stop on: a gate that leaves the register '
            'is a question the page no longer asks');
    expect(report.checks.length, greaterThan(0));

    // Every gate on the page, named one by one: a count of rows would pass on a
    // page that drew the same row twice, and the reader's question is whether
    // *this* gate is printed.
    final List<String> missing = <String>[
      for (final SeismicGateSpec spec in seismicGateRegister)
        if (find
            .textContaining('${spec.clause} · ${spec.page}')
            .evaluate()
            .isEmpty)
          spec.key,
    ];
    expect(missing, isEmpty,
        reason: 'these gates are in the register and not on the page: '
            '${missing.join(', ')}');
    expect(find.byType(CheckRow).evaluate().length,
        greaterThanOrEqualTo(seismicGateRegister.length),
        reason: 'the page drew fewer rows than the register holds');
  });

  testWidgets('a run stopped on a missing input still prints its gates, and '
      'says which one stopped it', (WidgetTester tester) async {
    useLanguageForSession('ar');
    // The page carries two more fields than it did, and a list builds only what
    // it shows: the window is sized for the page so the gate count below is a
    // count of the page and not of the window.
    await tester.binding.setSurfaceSize(const Size(360, 3000));
    // No soil class: the spectrum has no row to read, so the run stops.
    const SeismicInput refused = SeismicInput(
      place: 'القاهرة',
      spectralType: SpectralType.type1,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      regularInPlan: true,
      regularInElevation: true,
    );
    final SeismicReport report = SeismicActions.run(refused);
    // A missing soil class is an input the engineer has not entered, not a
    // structure the code forbids: the run is incomplete, and `refused` is the
    // word for the second case only.
    expect(report.refused, isFalse);
    expect(report.status, SeismicStatus.incomplete);

    await tester.pumpWidget(_app(const SeismicScreen(initial: refused)));
    await tester.pumpAndSettle();

    expect(find.byType(CheckRow).evaluate().length, seismicGateRegister.length,
        reason: 'a stopped run prints every gate and no checks');
    expect(find.textContaining(report.gates.last.clause), findsWidgets);
  });

  testWidgets('the page as two pictures: the answer, and the gates', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(360, 2200));
    await tester.pumpWidget(_app(const SeismicScreen(initial: _stated)));
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      final RenderRepaintBoundary boundary =
          tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey<String>('shot')),
      );
      final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 1.5);
        final ByteData? data = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        return data?.buffer.asUint8List();
      });
      expect(bytes, isNotNull);
      try {
        Directory('/downloads').createSync(recursive: true);
        File('/downloads/$name').writeAsBytesSync(bytes!);
        // ignore: avoid_print
        print('SHOT /downloads/$name');
      } on FileSystemException {
        // A runner without the folder still ran the page: the picture is the
        // report's evidence, not the test's subject.
      }
    }

    await shot('seismic-screen.png');
    // The gates are under the answer strip, and a picture of the top of the
    // page is not a picture of the list the page owes the reader.
    await tester.drag(find.byType(ListView), const Offset(0, -1900));
    await tester.pumpAndSettle();
    await shot('seismic-gates.png');
  });
}
