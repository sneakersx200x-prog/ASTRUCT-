// The steps the run took, printed on the page.
//
// `SeismicReport.steps` carried one sentence per step with the clause and the
// page behind it, and nothing in lib read it: the page printed the numbers and
// hid how they were made. A step that did not compute stays in the list with
// its state, because a list that drops it makes the run look finished.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import '../support/out.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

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

/// The page is behind the site gate: a seismic run needs a place, and a project
/// with no place is refused before it runs. The place here is Cairo from the
/// code's own table, so the run has a zone and a ground acceleration to read.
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

/// The same building with no elastic drift entered: the stability coefficient
/// cannot be computed, and the step that carries it must say so.
const SeismicInput _noDrift = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900),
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

Widget _appEn(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = false;
  s.openProject(_placed());
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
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
    await _load('IBM Plex Sans Arabic',
        'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _load('MaterialIcons', 'test/fixtures/fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('the page prints the run its steps, with the clause behind each',
      (WidgetTester tester) async {
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(360, 30000));
    final SeismicReport report = SeismicActions.run(_stated);
    expect(report.steps, isNotEmpty,
        reason: 'a run with no steps has nothing to print, and this building '
            'is stated in full');

    await tester.pumpWidget(_app(const SeismicScreen(initial: _stated)));
    await tester.pumpAndSettle();

    // The card, its count, and the steps themselves: a count without the rows
    // is a promise the reader cannot check.
    expect(find.text('إزاي كل رقم اتكوّن'), findsOneWidget);
    expect(find.text('${report.steps.length}'), findsWidgets);

    final List<String> missing = <String>[
      for (final SeismicStep st in report.steps)
        if (find.text(st.textIn(arabic: true)).evaluate().isEmpty) st.key,
    ];
    expect(missing, isEmpty, reason: 'a step the run took is not on the page');

    // The claim marker is a badge, never a sentence inside the line: an English
    // editorial note inside an Arabic line is an internal word on the reader's
    // page. And the count of claim steps is a fact the page states.
    final List<SeismicStep> claims =
        report.steps.where((SeismicStep s) => s.claimOnly).toList();
    // ignore: avoid_print
    print('CLAIM STEPS: ${claims.length} of ${report.steps.length} '
        '${claims.map((SeismicStep s) => s.key).toList()}');
    for (final SeismicStep st in report.steps) {
      expect(st.textIn(arabic: true).contains('[claim:'), isFalse,
          reason: 'the step ${st.key} still carries the marker in its line');
    }
    if (claims.isNotEmpty) {
      await tester.scrollUntilVisible(
        find.text(claims.first.textIn(arabic: true)),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('الصفحة اتزارت'), findsWidgets);
    }

    // A step whose input is missing is in the trace and marked, not dropped:
    // this building has no elastic drift, so theta has no answer.
    final SeismicReport noDrift = SeismicActions.run(_noDrift);
    final SeismicStep theta = noDrift.steps.firstWhere(
      (SeismicStep s) => s.key == 'theta',
      orElse: () => throw StateError('the theta step left the trace'),
    );
    expect(theta.computed, isFalse,
        reason: 'theta with no elastic drift has no answer, and the step says '
            'so');

    // The picture: the card as the reader sees it, so the placement and the
    // Arabic line are checked by eye and not only by finder.
    await tester.binding.setSurfaceSize(const Size(360, 2200));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('إزاي كل رقم اتكوّن'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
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
    outputFile('seismic-steps.png').writeAsBytesSync(bytes!);

    // A step that did not compute says so beside its sentence.
    for (final SeismicStep st in report.steps.where((SeismicStep s) => !s.computed)) {
      expect(find.text('مش محسوب'), findsWidgets,
          reason: 'the step ${st.key} did not compute and the page does not '
              'say so');
    }
  });

  testWidgets('the badge is in the page own language', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('en');
    await tester.binding.setSurfaceSize(const Size(360, 2200));
    await tester.pumpWidget(_appEn(const SeismicScreen(initial: _stated)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('page visited, text not copied'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    // The badge in English, and no Arabic left where the badge sits: an Arabic
    // badge on an English page is the same fault the other way round.
    expect(find.text('page visited, text not copied'), findsWidgets);
    expect(find.textContaining('الصفحة اتزارت'), findsNothing);
    // The detailing card is on the same page and was Arabic under an English
    // heading: the clause titles and the items now carry their own English, and
    // a sheet that runs in one language says so here.
    expect(find.textContaining('مطاولية'), findsNothing,
        reason: 'the detailing card still prints an Arabic clause title on the '
            'English page');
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
    outputFile('seismic-steps-en.png').writeAsBytesSync(bytes!);
  });
}
