// The inputs sketch stops the moment the design draws the bars.
//
// The sketch carries a line saying the bars and the cover come with the design.
// That line is true only while there is no design: a page that drew bars and
// still said the bars were to come would be telling the reader that the drawing
// on it was not the section he asked for. The two are alternatives, and this
// holds them apart.
//
// The building is the one `columns_screen_test` designs with - a fixture that
// leaves the end case or the bracing unstated designs nothing, so a smaller
// project measures the wrong page.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/painters/column_sketch_painter.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
      name: 'b501q',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[4, 4, 4],
          'floors': 5.0,
          'storeyHeights': <double>[3.5, 3, 3, 3, 3],
          'columnSideM': 0.5,
          'columnEndCase': 1,
          'columnBraceX': 1,
          'columnBraceY': 1,
          'braceConditions': true,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        'loads': <String, dynamic>{
          'gConc': 25.0,
          'finishes': 1.995,
          'plaster': 0.4,
          'partitions': 1.0,
          'extra': 0.0,
          'roofFinishes': 2.0,
          'live': 2.0,
          'roofLive': 2.0,
        },
        'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
        'column': <String, dynamic>{'ke': 1.0},
      },
    );

void main() {
  testWidgets('a designed column draws the section, not the inputs sketch',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 15000);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(isAr: true, webFonts: false)
      ..openProject(_project());
    addTearDown(state.dispose);
    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: ColumnsScreen()),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));

    expect(
      find.byWidgetPredicate(
          (Widget w) => w is CustomPaint && w.painter is ColumnSectionPainter),
      findsWidgets,
      reason: 'the designed column draws its section',
    );
    expect(
      find.byWidgetPredicate(
          (Widget w) => w is CustomPaint && w.painter is ColumnSketchPainter),
      findsNothing,
      reason: 'the sketch is for a page with no design: its line says the bars '
          'are still to come, and here they are drawn',
    );
  });
}
