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
    expect(find.textContaining('Bottom, short span', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('Bottom, long span', skipOffstage: false), findsOneWidget);
    // The numbers are mm2/m and they are there, not a dash.
    expect(find.textContaining('mm²/m', skipOffstage: false), findsWidgets);
    // The bars the panel was designed with carry an anchorage length: a design
    // that shows the steel and not the length it needs is half a design.
    expect(find.textContaining('Anchorage, bottom', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('Anchorage, top', skipOffstage: false), findsOneWidget);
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
    // The thickness rows still show their own steel; the two-way card is the
    // one that has nothing to say, and it says it by not listing a direction.
    expect(find.textContaining('Bottom, short span', skipOffstage: false), findsNothing);
    expect(find.textContaining('Not computed', skipOffstage: false), findsWidgets);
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
}
