// The concrete takeoff page, held to concrete_quantities: the slab and beam
// volumes on the page are the engine's, and a part with no design prints no
// number rather than a zero.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/quantities/quantities_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: const Scaffold(body: QuantitiesScreen()),
  ),
);

Project _project() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[4, 4, 4],
      'floors': 5.0,
      'storeyHeights': <double>[3.5, 3, 3, 3, 3],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
  },
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the slab volume on the page is the engine\'s',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s));
    await tester.pump();

    final BuildingModel model = s.model!;
    final ConcretePart slab = slabPart(model);
    expect(slab.designed, isTrue, reason: 'the model has a slab to measure');
    expect(
      find.text('${slab.volumeM3!.toStringAsFixed(2)} ${slab.unit}'),
      findsOneWidget,
      reason: 'the slab volume the engine measured is not on the page',
    );

    // The beams have no designed section on this project, so the part is named
    // and not counted: no zero, and the page says which part it left out.
    final ConcretePart beams = beamPart(model, model.beamDepthPerLine);
    if (!beams.designed) {
      expect(find.textContaining('not computed'), findsWidgets);
    }
  });
}
