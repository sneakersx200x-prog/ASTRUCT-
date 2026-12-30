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
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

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
  final Project p = Project(name: 'seismic detailing');
  p.put(StorageKey.modelXSpans, <double>[5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 2);
  p.put(StorageKey.modelStoreyHeights, <double>[3.0, 3.0]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.loadsGConc, 25.0);
  p.put(StorageKey.loadsFinishes, 1.995);
  p.put(StorageKey.loadsPlaster, 0.4);
  p.put(StorageKey.loadsPartitions, 1.0);
  p.put(StorageKey.loadsExtra, 0.0);
  p.put(StorageKey.loadsRoofFinishes, 2.0);
  p.put(StorageKey.loadsLive, 2.0);
  p.put(StorageKey.loadsRoofLive, 2.0);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  if (withFootingInputs) {
    p.put(StorageKey.soilBearing, 250.0);
    p.put(StorageKey.soilFoundingDepth, 1.5);
    p.put(StorageKey.footingsCover, 75.0);
    p.put(StorageKey.footingsFcu, 30.0);
    p.put(StorageKey.footingsFy, 400.0);
    p.put(StorageKey.footingsServiceRatio, 1.4);
    p.put(StorageKey.soilUnitWeight, 18.0);
    p.put(StorageKey.footingsConcreteDensity, 25.0);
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

void main() {
  testWidgets('the bases clause is in the same list as the frame clauses, '
      'and it names the base it was read on', (WidgetTester tester) async {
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
    expect(design!.results, isNotEmpty,
        reason: 'the test project must design at least one footing');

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
    state.project!.put(StorageKey.loadsLive, 6.0);
    state.noteValueWritten();
    await tester.pumpAndSettle();
    expect(footingDesignRuns, greaterThan(before),
        reason: 'the page did not follow a value written behind it');
  });

  testWidgets('a project with no footing inputs prints the clause as not '
      'computed, with the missing input named', (WidgetTester tester) async {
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
