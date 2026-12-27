// A hollow-block floor is weighed here and not designed: `ribbed_slab.dart`
// holds the ribbed design and nothing calls it, so the screen must say that
// rather than print a solid slab's numbers for a ribbed floor. Choosing the
// kind is the input; the cards changing is the output.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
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

Project _project(String kind) {
  final Project p = Project(name: 'slab');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('slab', 'cover', 25);
  p.setValue('slab', 'barDia', 12);
  p.setValue('slab', 'thickness', 180);
  p.setValue('slab', 'kind', kind);
  return p;
}

BuildingModel _model() => BuildingModel(
  xSpans: const <double>[5],
  ySpans: const <double>[6],
  floors: 5,
  columnSideM: 0.50,
  beamWidthM: 0.25,
  slabThicknessM: 0.18,
  loads: LoadModel.of(
    const LoadsInputs(
      gConc: 25,
      tSlab: 180,
      finishes: 1.5,
      plaster: 0.5,
      partitions: 1.0,
      extra: 0.5,
      roofFinishes: 2.0,
      live: 2.0,
      roofLive: 1.5,
    ),
    slabThicknessM: 0.18,
    wallKnm2: 5.34,
    wallHeightM: 2.85,
  ),
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('a hollow-block floor is named as not designed, and carries no design',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 5200));
    await tester.pumpWidget(_host(SlabScreen(
      project: _project('hollowBlock'),
      model: _model(),
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 27)),
    )));
    await tester.pump();

    // The three cards that would print a design say why they do not.
    expect(find.byKey(const ValueKey<String>('ribbedNotDesigned')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ribbedNotDesignedBays')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('ribbedNotDesignedMesh')), findsOneWidget);
    // And no bay row is there to be read as a design.
    expect(find.byKey(const ValueKey<String>('X1-Y1-bottomShort')), findsNothing);
  });

  testWidgets('the same building as a solid slab carries its design',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 5200));
    await tester.pumpWidget(_host(SlabScreen(
      project: _project('solid'),
      model: _model(),
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 27)),
    )));
    await tester.pump();

    expect(find.byKey(const ValueKey<String>('ribbedNotDesigned')), findsNothing);
    expect(find.byKey(const ValueKey<String>('X1-Y1-bottomShort')), findsOneWidget);
  });

  testWidgets('switching the kind switches the design off, and back on',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 5200));
    await tester.pumpWidget(_host(SlabScreen(
      project: _project('solid'),
      model: _model(),
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 27)),
    )));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('X1-Y1-bottomShort')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('slabKind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hollow block').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('X1-Y1-bottomShort')), findsNothing);
    expect(find.byKey(const ValueKey<String>('ribbedNotDesignedBays')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('slabKind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solid').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('X1-Y1-bottomShort')), findsOneWidget);
  });
}
