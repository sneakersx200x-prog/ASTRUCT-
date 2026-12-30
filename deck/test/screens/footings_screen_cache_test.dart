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
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project() {
  final Project p = Project(name: 'page');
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
  // The bearing capacity is the soil card's number (Inputs!C90), and this
  // page reads it: it is not one of the fields the page types into.
  p.put(StorageKey.soilBearing, 250);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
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
    footingsForModel(model, config: config, lateralCases: const <LateralCase>[]);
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
    state.project!.put(StorageKey.loadsLive, 6.0);
    state.noteValueWritten();
    await tester.pumpAndSettle();
    expect(footingDesignRuns, greaterThan(afterTyping),
        reason: 'the page did not follow a value written behind it');
  });
}
