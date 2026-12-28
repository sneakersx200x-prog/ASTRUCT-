// The loop the report depends on: what the screen designs today, the project
// alone must be able to rebuild tomorrow.
//
// This test types the nine numbers on the screen, saves, writes the project to
// JSON the way the store does, reads it back, and rebuilds the plate from the
// reloaded project - then compares the two plates line for line. Not "the field
// is present": the same drawing.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/engine/design/slab/slab_project_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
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

String _plate(Project p) {
  final SlabProjectRead read = slabFromProject(p);
  expect(read.panel, isNotNull,
      reason: 'the project has to hold every number the plate needs: '
          '${read.missing}');
  return SlabDxf.document(
    project: p,
    inputs: read.inputs!,
    panel: read.panel!,
  ).toDxf();
}

void main() {
  testWidgets('the plate is the same after the project is saved and reopened',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3200));
    final Project project = Project(name: 'round trip');
    await tester.pumpWidget(_host(SlabScreen(project: project, save: _keep)));
    await tester.pump();

    // The nine the panel is designed on, typed the way he types them.
    const Map<String, String> typed = <String, String>{
      'fcu': '30',
      'fy': '400',
      'cover': '25',
      'barDia': '12',
      'thickness': '180',
      'topMeshDia': '8',
      'topMeshSpacing': '150',
      'spanM': '4',
      'otherSpanM': '8',
      'wu': '12.5',
      'continuity': '1',
    };
    for (final MapEntry<String, String> e in typed.entries) {
      final Finder f = find.byKey(ValueKey<String>(e.key));
      expect(f, findsOneWidget, reason: 'the ${e.key} field is on the screen');
      await tester.enterText(f, e.value);
      await tester.pump();
    }

    // The plate the screen stands behind right now.
    final String now = _plate(project);
    expect(now, contains('TOP MESH Ø8 @ 150 c/c'));
    // And the card says so, from the project rather than from the controllers.
    expect(find.text('Rebuilt from the project'), findsOneWidget);

    // The store's own round trip: the same JSON the file would hold.
    final String json = jsonEncode(project.toJson());
    final Project reopened = Project.fromJson(
      jsonDecode(json) as Map<String, dynamic>,
    );

    // The four are in the file, so nothing depends on the widget still existing.
    expect(reopened.maybeNumber('slab', 'spanM'), 4);
    expect(reopened.maybeNumber('slab', 'otherSpanM'), 8);
    expect(reopened.maybeNumber('slab', 'wu'), 12.5);
    expect(reopened.maybeNumber('slab', 'continuity'), 1);

    expect(_plate(reopened), now,
        reason: 'the same plate has to come back out of the project alone');
  });

  testWidgets('a project without the four names them and draws no plate',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 3200));
    final Project project = Project(
      name: 'section only',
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

    final SlabProjectRead read = slabFromProject(project);
    expect(read.panel, isNull);
    expect(read.missing, contains('Span L'));
    expect(find.text('Not enough saved to rebuild it'), findsOneWidget);
    // No plate line anywhere: the card prints the gap, not a drawing.
    expect(find.textContaining('TOP MESH'), findsNothing);
  });
}
