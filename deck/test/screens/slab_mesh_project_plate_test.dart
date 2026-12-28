// بند ٩'s mesh line, end to end: typed on the screen, held by the project,
// read back by the one reader, and printed on the plate.
//
// The loop matters more than the field: a mesh that lives in a controller is a
// mesh the plate can print today and nobody can rebuild tomorrow.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/slab/slab_project_design.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/slab_from_project.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Future<SaveResult> _keep(Project p) async => SaveResult.saved(DateTime.now());

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: child),
    ),
  );
}

/// The plate's own text, drawn from what the project holds.
String _plate(Project p) => SlabDxf.document(
      project: p,
      inputs: SlabInputs(
        fcu: p.maybeNumber('slab', 'fcu')!,
        fy: p.maybeNumber('slab', 'fy')!,
        cover: p.maybeNumber('slab', 'cover')!,
        barDiameter: p.maybeNumber('slab', 'barDia')!,
        thickness: p.maybeNumber('slab', 'thickness')!,
        topMesh: slabFromProject(p).topMesh,
      ),
      panel: designOneWayPanel(
        spanM: 4,
        otherSpanM: 8,
        wu: 12.5,
        fcu: 30,
        fy: 400,
        thickness: 180,
        cover: 25,
        barDiameter: 12,
        continuity: 1,
      ),
    ).toDxf();

void main() {
  testWidgets('the mesh typed on the screen is the line the plate prints',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3200));
    final Project project = Project(
      name: 'mesh',
      modules: <String, Map<String, dynamic>>{
        'slab': <String, dynamic>{
          'fcu': 30.0,
          'fy': 400.0,
          'cover': 25.0,
          'barDia': 12.0,
          'thickness': 180.0,
        },
      },
    );
    await tester.pumpWidget(_host(SlabScreen(project: project, save: _keep)));
    await tester.pump();

    // Nothing called yet: the plate says so with a dash, and no zero anywhere.
    expect(_plate(project), contains('TOP MESH —'));
    expect(_plate(project), isNot(contains('TOP MESH 0')));

    await tester.enterText(find.byKey(const ValueKey<String>('topMeshDia')), '8');
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey<String>('topMeshSpacing')), '250');
    await tester.pump();
    expect(_plate(project), contains('TOP MESH Ø8 @ 250 c/c'));

    // A different spacing is a different line on the drawing, not just a
    // different number in the file.
    await tester.enterText(find.byKey(const ValueKey<String>('topMeshSpacing')), '150');
    await tester.pump();
    expect(_plate(project), contains('TOP MESH Ø8 @ 150 c/c'));
    expect(_plate(project), isNot(contains('@ 250')));

    // Cleared: back to the dash, because a blank field is absent and not zero.
    await tester.enterText(find.byKey(const ValueKey<String>('topMeshSpacing')), '');
    await tester.pump();
    expect(_plate(project), contains('TOP MESH —'));
  });
}
