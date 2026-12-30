// The tie is designed on its own weight, and the page says so.
//
// The engine has written the note since the tie engine was written: the soil
// above the tie and the seismic axial force are not in the number. Nobody read
// it - the page printed a bar with no word about where it came from, and a
// clause minimum read as a design is the defect. This is the line, and it is
// asserted rather than looked at.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('the tie page says its steel is the minimum, not an analysis',
      (WidgetTester tester) async {
    final BuildingModel model = BuildingModel.forTests(
      xSpans: const <double>[4, 4, 4],
      ySpans: const <double>[4, 4],
      floors: 1,
      storeyHeightM: 3.0,
      columnSideM: 0.4,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
      // The ties run between the pads, so the model has to carry them: a page
      // with no pads has no tie to warn about.
      footings: <FootingNode>[
        for (var i = 0; i < 4; i++)
          FootingNode(
            id: 'F${i + 1}',
            xM: (i % 2) * 8.0,
            yM: (i ~/ 2) * 4.0,
            widthM: 1.8,
            lengthM: 1.8,
            depthM: 0.4,
            columnId: 'C${i + 1}',
          ),
      ],
    );
    // Tall enough that the list builds its last card: a lazy list does not
    // build what is below the fold, and a warning nobody built is not a warning
    // the page has.
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(body: TieBeamsScreen(model: model)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.textContaining('حد أدنى من الكود ومش ناتج تحليل'),
      findsOneWidget,
      reason: 'the page must say the steel is the clause minimum',
    );
  });
}
