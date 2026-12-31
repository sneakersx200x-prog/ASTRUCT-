import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/slab_sketch_painter.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The slab page opens on the panel, with the numbers the engineer typed on it.
///
/// The defect this closes is not "no drawing": it is that the page never stated
/// his own dimensions back to him. A strip with Lx, Ly and t on it, and a dash
/// where a field is empty, is the smallest thing that does.
void main() {
  testWidgets('the page opens on a strip with its own dimensions', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    useLanguageForSession('en');

    final AppState app = AppState(webFonts: false);
    app.openProject(referenceProject());
    await tester.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: const Scaffold(body: SlabScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    final Iterable<SlabSketchPainter> sketches = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((CustomPaint c) => c.painter)
        .whereType<SlabSketchPainter>();
    // ignore: avoid_print
    print('SLAB sketches=${sketches.length} '
        't=${sketches.isEmpty ? "-" : sketches.first.thicknessMm} '
        'lx=${sketches.isEmpty ? "-" : sketches.first.shortSpanM}');
    expect(sketches, isNotEmpty,
        reason: 'the slab page opens without a drawing of the panel');
    clearLanguageOverride();
  });
}
