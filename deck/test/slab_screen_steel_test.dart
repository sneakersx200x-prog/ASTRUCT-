// The slab screen shows steel, not only a thickness.
//
// The panel's spans and load come from the building the screen is handed; the
// grades come from the five fields it already holds. A model with no loads has
// no panel, and the card says so instead of showing a steel area of zero.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState state = AppState(webFonts: false, isAr: false);
  return AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
      home: Scaffold(body: child),
    ),
  );
}

Project _project() {
  final p = Project(name: 'slab');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('slab', 'cover', 25);
  p.setValue('slab', 'barDia', 12);
  p.setValue('slab', 'thickness', 140);
  return p;
}

BuildingModel _model({bool withLoads = true}) => BuildingModel(
  xSpans: const <double>[5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  columnSideM: 0.50,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
  loads: withLoads
      ? LoadModel.of(
          const LoadsInputs(
            gConc: 25,
            tSlab: 140,
            finishes: 1.5,
            plaster: 0.5,
            partitions: 1.0,
            extra: 0.5,
            roofFinishes: 2.0,
            live: 2.0,
            roofLive: 1.5,
          ),
          slabThicknessM: 0.14,
          wallKnm2: 5.34,
          wallHeightM: 2.96,
        )
      : null,
);

void main() {
  testWidgets('a panel with a building and grades shows steel in both directions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(SlabScreen(project: _project(), model: _model())),
    );
    await tester.pump();
    // The list builds lazily, so the card below the fold is scrolled to before
    // it is looked for.
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump();
    // One row per bay, not one row for the floor: this grid is 2 x 2, so four
    // bays carry their own short-span steel and their own long-span steel.
    expect(find.textContaining('Bottom, short span', skipOffstage: false), findsNWidgets(4));
    expect(find.textContaining('Bottom, long span', skipOffstage: false), findsNWidgets(4));
    // The numbers are mm2/m and they are there, not a dash.
    expect(find.textContaining('mm²/m', skipOffstage: false), findsWidgets);
    // The bars each panel was designed with carry an anchorage length: a design
    // that shows the steel and not the length it needs is half a design.
    expect(find.textContaining('Anchorage, bottom', skipOffstage: false), findsNWidgets(4));
    expect(find.textContaining('Anchorage, top', skipOffstage: false), findsNWidgets(4));
  });

  testWidgets('a model with no loads says what it is waiting for', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(SlabScreen(project: _project(), model: _model(withLoads: false))),
    );
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump();
    // Every bay says what it is waiting for instead of showing steel: the load
    // the design needs is the building's, and this building has none.
    expect(find.textContaining('Bottom, short span', skipOffstage: false), findsNothing);
    expect(find.textContaining('the building and its loads', skipOffstage: false),
        findsWidgets);
  });

  testWidgets('two bays with different spans carry different steel', (
    WidgetTester tester,
  ) async {
    // A 4.0 m bay and a 6.0 m bay in the same grid. The screen designs each bay
    // on its own spans, so the two rows cannot hold the same number - and if
    // they did, the loop would still be on bay (0, 0) with its answer copied
    // across the table.
    final BuildingModel model = BuildingModel(
      xSpans: const <double>[4, 6],
      ySpans: const <double>[5, 5],
      floors: 5,
      columnSideM: 0.50,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
      loads: LoadModel.of(
        const LoadsInputs(
          gConc: 25,
          tSlab: 140,
          finishes: 1.5,
          plaster: 0.5,
          partitions: 1.0,
          extra: 0.5,
          roofFinishes: 2.0,
          live: 2.0,
          roofLive: 1.5,
        ),
        slabThicknessM: 0.14,
        wallKnm2: 5.34,
        wallHeightM: 2.96,
      ),
    );
    // The table is 28 rows for four bays, so the whole card is laid out on a
    // tall surface rather than dragged into view: a row that is not built
    // cannot be read, and a test that only sees the first bay would pass on the
    // very bug this test is for.
    await tester.binding.setSurfaceSize(const Size(390, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _host(SlabScreen(project: _project(), model: model)),
    );
    await tester.pump();
    String steel(String bay) => (tester.widget<Text>(
          find.byKey(ValueKey<String>('$bay-bottomShort'), skipOffstage: false),
        ))
        .data!;
    final String small = steel('X1-Y1');
    final String large = steel('X2-Y1');
    expect(small, contains('mm²/m'));
    expect(large, contains('mm²/m'));
    expect(large, isNot(small),
        reason: 'the 6.0 m bay must not be designed on the 4.0 m bay');
  });

  testWidgets('no building at all is named as the missing input', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(SlabScreen(project: _project())));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump();
    expect(find.textContaining('the building and its loads', skipOffstage: false),
        findsOneWidget);
  });
  testWidgets('the slab kind decides the self weight: hollow is lighter', (
    WidgetTester tester,
  ) async {
    // Solid 250 mm is 25 x 0.25 = 6.25 kN/m2. A hollow-block floor at the same
    // overall depth weighs less, because part of that depth is void - and the
    // screen asks which one it is rather than assuming the heavy case.
    final p = _project();
    p.setValue('slab', 'thickness', 250);
    await tester.pumpWidget(_host(SlabScreen(project: p, model: _model())));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    expect(find.textContaining('6.25', skipOffstage: false), findsOneWidget);
    // Back to the top for the picker, which is in the first card.
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('slabKind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hollow block').last);
    await tester.pumpAndSettle();
    expect(p.value<String>('slab', 'kind'), 'hollowBlock');
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    expect(find.textContaining('6.25', skipOffstage: false), findsNothing);
    // And it says why: the rib geometry and the block's density are what a
    // hollow-block floor needs and this screen does not hold yet.
    expect(find.textContaining('ribGeometry', skipOffstage: false),
        findsOneWidget);
  });

  testWidgets('a hollow-block floor weighs what its ribs and block say', (
    WidgetTester tester,
  ) async {
    // ts 60, b 120, e 400, t 300, block 8, concrete 25:
    //   below = 0.24, S = e + b = 520
    //   topping 0.06 x 25              = 1.500
    //   ribs    (120/520) x 0.24 x 25  = 1.385
    //   blocks  (400/520) x 0.24 x 8   = 1.477
    //   total                          = 4.36 kN/m2
    final p = _project();
    p.setValue('slab', 'kind', 'hollowBlock');
    p.setValue('slab', 'thickness', 250);
    p.setValue('slab', 'topping', 60);
    p.setValue('slab', 'ribWidth', 120);
    p.setValue('slab', 'ribSpace', 400);
    p.setValue('slab', 'ribDepth', 300);
    p.setValue('slab', 'blockDensity', 8);
    await tester.pumpWidget(_host(SlabScreen(project: p, model: _model())));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    expect(find.textContaining('4.36', skipOffstage: false), findsOneWidget);

    // A lighter block is a lighter floor: the input moves and the figure moves
    // with it. 4 instead of 8 takes the block part to 0.738, total 3.62.
    await tester.enterText(find.byKey(const ValueKey<String>('blockDensity')),
        '4');
    await tester.pump();
    expect(find.textContaining('4.36', skipOffstage: false), findsNothing);
    expect(find.textContaining('3.62', skipOffstage: false), findsOneWidget);
    expect(p.value<double>('slab', 'blockDensity'), 4);
  });
}
