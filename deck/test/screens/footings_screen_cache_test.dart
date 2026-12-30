import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart' show LateralCase;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';

Project _project() {
  final Project p = Project(name: 'page');
  p.setValue('model', 'xSpans', <double>[5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 2);
  p.setValue('model', 'storeyHeights', <double>[3.0, 3.0]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  // The bearing capacity is the soil card's number (Inputs!C90), and this
  // page reads it: it is not one of the fields the page types into.
  p.setValue('soil', 'bearing', 250);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  return p;
}

/// A widget that can be told to rebuild, so "a rebuild" in this test is a
/// rebuild and not a frame: pumping the same tree again marks nothing dirty.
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

void main() {
  testWidgets('the page designs once per set of values, not once per rebuild',
      (WidgetTester tester) async {
    useLanguageForSession('ar');
    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);
    addTearDown(clearLanguageOverride);

    tester.view.physicalSize = const Size(430, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final GlobalKey<_TickerState> ticker = GlobalKey<_TickerState>();
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Scaffold(
            body: _Ticker(key: ticker, child: const FootingsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final MapEntry<String, String> e in <String, String>{
      'foundingDepth': '1.5',
      'cover': '75',
      'fcu': '30',
      'fy': '400',
      'serviceRatio': '1.4',
      // The engine holds no default for the two densities, so a page that does
      // not state them has no design to cache and this test would measure a
      // counter that never moves.
      'soilDensity': '18',
      'concreteDensity': '25',
    }.entries) {
      await tester.enterText(find.byKey(ValueKey<String>(e.key)), e.value);
      await tester.pumpAndSettle();
    }

    // One design run, timed on the same model, so the saving is a number and
    // not a claim: the page used to pay this on every rebuild above.
    final BuildingModel model = state.model!;
    const FootingsConfig config = FootingsConfig(
      qAllow: 250,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.4,
    );
    final Stopwatch one = Stopwatch()..start();
    footingsForModel(
      model,
      lateralCases: const <LateralCase>[],
      config: config,
      columnsConfig: columnsConfigOf(
      model: model,
      project: model.inputs?.project,
      fcu: config.fcu,
      fy: config.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
    ),
    );
    one.stop();
    // ignore: avoid_print
    print('ONE DESIGN RUN ${one.elapsedMicroseconds / 1000} ms '
        '(the cost 20 rebuilds used to pay 20 times)');

    final int afterTyping = footingDesignRuns;
    expect(afterTyping, greaterThan(0),
        reason: 'the page must design something to be counted');

    // Twenty rebuilds that change nothing: a theme, a scroll, a repaint, a
    // keystroke in another field. The design must not run again.
    final Stopwatch watch = Stopwatch()..start();
    for (int i = 0; i < 20; i++) {
      ticker.currentState!.tick();
      await tester.pump();
    }
    watch.stop();
    // ignore: avoid_print
    print('REBUILDS 20 real rebuilds in ${watch.elapsedMilliseconds} ms, '
        'design runs before=$afterTyping after=$footingDesignRuns');

    expect(footingDesignRuns, afterTyping,
        reason: 'the page designed again for rebuilds that changed nothing');

    // And a value written into the project does run it again: the cache is not
    // a snapshot, it is a cache of the current values.
    state.project!.setValue('loads', 'live', 6.0);
    state.noteValueWritten();
    await tester.pumpAndSettle();
    expect(footingDesignRuns, greaterThan(afterTyping),
        reason: 'the page did not follow a value written behind it');
  });
}
