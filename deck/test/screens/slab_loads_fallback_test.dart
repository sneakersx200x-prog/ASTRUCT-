// The slab page may not go silent.
//
// The building's model is null while any of the eight loads is missing, and the
// page used to fall back to a slab/wu copy a new project does not hold: the
// design load was null, the panel was null, and the results card printed a
// missing-input line with no design and no reason a reader could act on. Two
// outcomes are allowed and silence is not one of them: design from what the
// project holds, or name the load that is missing and where it is entered.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _app(Project p, Widget child) {
  final AppState s = AppState(webFonts: false);
  s.openProject(p);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SizedBox(height: 2600, child: child)),
    ),
  );
}

Project _project({required bool withExtra}) => Project(
      name: 'loads',
      modules: <String, Map<String, dynamic>>{
        'slab': <String, dynamic>{
          'type': 0.0,
          'thickness': 140.0,
          'spanM': 4.0,
          'otherSpanM': 5.0,
          'fcu': 30.0,
          'fy': 400.0,
          'barDia': 12.0,
        },
        'loads': <String, dynamic>{
          'gConc': 25.0,
          'finishes': 1.995,
          'plaster': 0.4,
          'partitions': 1.0,
          if (withExtra) 'extra': 0.0,
          'roofFinishes': 1.5,
          'live': 3.0,
          'roofLive': 1.0,
        },
      },
    );

void main() {
  testWidgets('with one load missing the page names it instead of going silent',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(_project(withExtra: false), const SlabScreen()));
    await tester.pumpAndSettle();
    final String page = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text t) => t.data ?? t.textSpan?.toPlainText() ?? '')
        .join('\n');
    expect(page, contains('Other dead load'),
        reason: 'the page did not name the load the project does not hold');
  });
}
