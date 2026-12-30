// The tie beams page designs its own pads.
//
// The page measured its ties between the footings a caller handed it, and the
// route hands it none: so a reader who opened the tie beams before the footings
// page read «مش محسوب» twice and a page that did nothing, and the order he
// opened two pages in was part of the answer. A page that works only after
// another page has been opened is a page that does not work.
//
// The fix is the page sizing its pads from the project's own column design,
// which is the same chain the footings page runs. This measures that: on the
// reference building, with nothing handed in, the page has ties to count.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('tie beams size their own pads with no design handed in', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    final Project p = referenceProject();
    state.openProject(p);
    final BuildingModel? model = modelFor3D(p);

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: TieBeamsScreen(model: model)),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));

    expect(
      find.textContaining('مش محسوب'),
      findsNothing,
      reason: 'the page designs its own pads instead of waiting for another page',
    );
    // A number it was designed for, not a blank page: the ties it found and
    // their concrete.
    expect(find.textContaining('كمرات الربط'), findsWidgets);
    expect(
      find.textContaining('m3'),
      findsWidgets,
      reason: 'the concrete of the ties is on the page, so a tie exists',
    );
  });
}
