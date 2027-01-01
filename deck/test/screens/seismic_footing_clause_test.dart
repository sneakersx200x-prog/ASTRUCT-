import 'dart:io';
import 'package:flutter/services.dart';
// 6-7-5-1 on the verification page: the bases' detailing is listed with the
// frame's, in one list, and it says which base carried the verdict.
//
// The clause was computed by the engine and printed nowhere: a detailing list
// that stops at the columns tells the engineer the chapter asks nothing of his
// footings. These tests hold the three states the page can be in - a designed
// base, a set of bases the project has not given the inputs for, and a page
// with no footings at all - and they hold the cost: the design is read once per
// write, not once per rebuild.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/engine/input/project/project.dart';

import '../fixtures/test_project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import '../support/footing_refusal.dart';

/// One stated building, the same one the seismic page's own test renders.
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

Project _project({required bool withFootingInputs}) {
  // The one fixture project, which designs: `_stated` describes five storeys of
  // 3.2 m and this building has them. The old fixture had two floors of 3.0 m,
  // so the seismic table and the model described two different buildings.
  // The storey count is the seismic table's, not a second answer: `_stated`
  // describes three storeys, and a model of five is the mismatch
  // `footingStoreyMismatch` refuses.
  final Project p = testProject(
    seismic: _stated,
    floors: _stated.storeys.length,
  );
  if (!withFootingInputs) {
    // The test that asks what the page prints when the pad's own inputs are
    // not entered: the footing cells go, and the column's cells stay, because
    // the question is about the footing design and not about the frame.
    for (final (String m, String k) in <(String, String)>[
      ('soil', 'bearing'),
      ('soil', 'foundingDepth'),
      ('soil', 'unitWeight'),
      ('footings', 'cover'),
      ('footings', 'fcu'),
      ('footings', 'fy'),
      ('footings', 'serviceRatio'),
      ('footings', 'concreteDensity'),
    ]) {
      p.clear(m, k);
    }
  }
  return p;
}

/// A widget that can be told to rebuild, so "a rebuild" here is a rebuild and
/// not a frame: pumping the same tree again marks nothing dirty.
class _Ticker extends StatefulWidget {
  const _Ticker({super.key, required this.child});
  final Widget child;
  @override
  State<_Ticker> createState() => _TickerState();
}

class _TickerState extends State<_Ticker> {
  void tick() => setState(() {});
  @override
  Widget build(BuildContext context) => widget.child;
}

Future<AppState> _pump(
  WidgetTester tester,
  Project project,
  GlobalKey<_TickerState> ticker,
) async {
  useLanguageForSession('ar');
  final AppState state = AppState(webFonts: false)..isAr = true;
  state.openProject(project);
  addTearDown(state.dispose);
  addTearDown(clearLanguageOverride);
  await tester.binding.setSurfaceSize(const Size(360, 30000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: RepaintBoundary(
          key: const ValueKey<String>('shot'),
          child: Scaffold(
            body: _Ticker(
            key: ticker,
              child: const SeismicScreen(initial: _stated),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return state;
}


/// The app's own faces, so the page is measured with the fonts it ships with.
/// Without them every glyph is a box of a different width, and a row that fits
/// on the phone overflows in the test or the other way round.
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
    await l.load();
  }
}


/// The phone this page is measured on: 360 wide with the app's own faces.
void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
}

void main() {
  setUpAll(_fonts);
  testWidgets('the bases clause is in the same list as the frame clauses, '
      'and it names the base it was read on', (WidgetTester tester) async {
    _phone(tester);
    final GlobalKey<_TickerState> ticker = GlobalKey<_TickerState>();
    final AppState state = await _pump(
      tester,
      _project(withFootingInputs: true),
      ticker,
    );

    // The design the page reads is the project's own: if it made no footing,
    // this test is asserting on a page that had nothing to print. Read through
    // the project's own reading, so the comparison is against the design the
    // project gives and not against a second implementation of it.
    final FootingsDesign? design =
        ProjectReading.read(project: state.project!, model: state.model!).footings;
    expect(design, isNotNull);
    expect(design!.results, isNotEmpty, reason: whyNoFootings(design!));

    expect(find.textContaining('6-7-5-1'), findsWidgets,
        reason: 'the footing clause is not on the verification page');
    expect(find.textContaining('p.6-77'), findsWidgets);

    // Which base: the clause's title carries the footing code, so a verdict
    // printed for a set of pads says which pad carried it.
    FootingResult worst = design.results.first;
    double lowest = worst.equilibrium?.axialKN ?? double.infinity;
    for (final FootingResult r in design.results.skip(1)) {
      final double a = r.equilibrium?.axialKN ?? double.infinity;
      if (a < lowest) {
        lowest = a;
        worst = r;
      }
    }
    final String code = worst.code;
    // A widget predicate rather than a text finder: the code is the engine's
    // own string built at runtime, and the language guard counts a finder built
    // from a variable as work outside its scope. The assertion is the same one.
    expect(
      find.byWidgetPredicate(
        (Widget w) => w is Text && (w.data ?? '').contains(code),
      ),
      findsWidgets,
      reason: 'the clause does not say which footing it was read on',
    );

    // And the design is read once per write: twenty rebuilds that change
    // nothing must not solve the building again.
    final int before = footingDesignRuns;
    for (int i = 0; i < 20; i++) {
      ticker.currentState!.tick();
      await tester.pump();
    }
    expect(footingDesignRuns, before,
        reason: 'the page designed the footings again for rebuilds that '
            'changed nothing');

    // A value written behind it does run it again: the cache follows the
    // project, it is not a snapshot.
    state.project!.setValue('loads', 'live', 6.0);
    state.noteValueWritten();
    await tester.pumpAndSettle();
    expect(footingDesignRuns, greaterThan(before),
        reason: 'the page did not follow a value written behind it');
  });

  testWidgets('a project with no footing inputs prints the clause as not '
      'computed, with the missing input named', (WidgetTester tester) async {
    _phone(tester);
    final GlobalKey<_TickerState> ticker = GlobalKey<_TickerState>();
    await _pump(tester, _project(withFootingInputs: false), ticker);

    expect(find.textContaining('6-7-5-1'), findsWidgets,
        reason: 'a clause the project cannot answer is still a clause the '
            'chapter asks: leaving it off reads as not applicable');
    expect(find.textContaining('مش محسوب'), findsWidgets,
        reason: 'the clause is printed but not marked as not computed');
    // The reason, not a zero: the bearing pressure is the input that is gone.
    // The sentence passes through trf, which isolates the Latin run it carries,
    // so the comparison strips the isolate marks first - the words are the
    // engine's, the marks are the page's.
    final String printed = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text t) => (t.data ?? '').replaceAll('\u2066', '').replaceAll('\u2069', ''))
        .join('\n');
    expect(printed.contains('bearing pressure'), isTrue,
        reason: 'the not-computed line does not name the missing input');
  });

  testWidgets('the English page prints the clause in English', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    // The clause's words are the page's: the engine carries the state, and the
    // page carries the sentence in its own language. An Arabic sentence on the
    // English page is the leak the engine guard exists to stop, one layer up.
    useLanguageForSession('en');
    final AppState state = AppState(webFonts: false);
    state.openProject(_project(withFootingInputs: true));
    addTearDown(state.dispose);
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(420, 30000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const Scaffold(body: SeismicScreen(initial: _stated)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Footings, raft foundations'), findsWidgets,
        reason: 'the English page does not print the clause in English');
    expect(find.textContaining('under seismic loads'), findsWidgets);
    expect(find.textContaining('القواعد وأساسات اللبشة'), findsNothing,
        reason: 'an Arabic sentence on the English page');
  });

}
