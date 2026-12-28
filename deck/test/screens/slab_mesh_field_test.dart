// بند ٩'s top mesh is a field the engineer sets, not a constant in the drawing.
//
// The screen writes the two numbers to the project, and the plate reads them
// from there. This test holds the first half: typing a diameter and a spacing
// puts them in the project, and clearing a field removes it rather than storing
// a zero.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

Project _p() => Project(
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

void main() {
  testWidgets('the mesh bar line is two fields, and typing them writes the project',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    final Project p = _p();
    await tester.pumpWidget(_host(SlabScreen(project: p)));
    await tester.pump();

    // The fields are on the screen, empty until called.
    expect(find.byKey(const ValueKey<String>('topMeshDia')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('topMeshSpacing')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey<String>('topMeshDia')), '8');
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey<String>('topMeshSpacing')), '150');
    await tester.pump();

    expect(p.maybeNumber('slab', 'topMeshDia'), 8);
    expect(p.maybeNumber('slab', 'topMeshSpacing'), 150);

    // Clearing one removes it from the project: a blank field is not a zero,
    // and the plate has to be able to tell the two apart.
    await tester.enterText(find.byKey(const ValueKey<String>('topMeshSpacing')), '');
    await tester.pump();
    expect(p.maybeNumber('slab', 'topMeshSpacing'), isNull);
    expect(p.maybeNumber('slab', 'topMeshDia'), 8);
  });
}
