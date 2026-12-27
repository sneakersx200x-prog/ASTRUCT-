@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/design/slab_drawings.dart';
import 'package:astruct/app_theme.dart';
import 'package:astruct/design/tokens.dart';
import 'package:astruct/report/report_page.dart';
import 'package:astruct/report/slab_report.dart';
import 'package:astruct/slab_engine.dart';
import 'package:astruct/slab_two_way.dart';
import 'package:astruct/app_theme.dart';

// The page as it will be printed, rendered at A4 and inspected as a picture
// before it goes anywhere near him.

Future<void> _fonts() async {
  // The static instances, the ones pubspec registers, and not the variable
  // `Manrope.ttf`. The variable file's wght axis defaults to 200 and the test
  // engine does not apply fontWeight to it, so a TextPainter asking for Manrope
  // got a face that drew the call-outs as empty boxes: a golden that could show
  // where a label sat and never what it said. A drawing whose numbers cannot be
  // read in the picture is a drawing nobody checked.
  for (final n in ['Manrope-w400', 'Manrope-w600', 'NotoSansArabic-Regular']) {
    final f = File('assets/fonts/$n.ttf');
    if (!f.existsSync()) continue;
    final l = FontLoader(n.startsWith('NotoSans') ? 'NotoSansArabic' : 'Manrope');
    l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  testWidgets('the slab report is one A4 page', (t) async {
    await _fonts();
    const inputs = SlabInputs(
      fcu: 30,
      fy: 400,
      cover: 20,
      barDiameter: 10,
      thickness: 140,
    );
    final d = designTwoWaySolid(
      shortSpan: 5.0,
      longSpan: 6.0,
      wuKnm2: 15.5,
      wDeadKnm2: 9.4,
      wLiveKnm2: 2.0,
      fcu: inputs.fcu,
      fy: inputs.fy,
      coverMm: inputs.cover,
      barMm: inputs.barDiameter,
      shortContinuity: 1,
      longContinuity: 0,
    )!;

    t.view.physicalSize = const Size(595, 842);
    t.view.devicePixelRatio = 1.0;
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        // The app's own theme: the sheet's styles take their family from it now,
        // and a bare MaterialApp hands them Roboto, which is a different width.
        theme: appTheme(Brightness.light),
        // The sheet reads its palette from a SheetScope, not from the Material
        // theme: without one it falls back to the dark palette and a light page
        // comes out white on white.
        builder: (context, child) => SheetScope(
          palette: SheetPalette.light,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Center(
          child: RepaintBoundary(
            child: ReportPage(
              doc: slabReportDoc(projectName: 'عمارة أ', inputs: inputs, d: d),
              drawing: SlabSectionDrawing(
                thicknessMm: inputs.thickness,
                coverMm: inputs.cover,
                barDiaMm: inputs.barDiameter,
                // A page is paper: the drawing takes the fixed paper ink, not
                // the ambient palette. Without this the section on a white
                // sheet was drawn in the dark theme's near-white.
                paper: true,
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/report_slab.png'),
    );
  });

  testWidgets('the paneled section prints its notes at paper size', (t) async {
    await _fonts();
    t.view.physicalSize = const Size(595, 842);
    t.view.devicePixelRatio = 1.0;
    await t.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        debugShowCheckedModeBanner: false,
        home: Center(
          child: RepaintBoundary(
            child: SizedBox(
              width: 520,
              height: 200,
              child: SlabSectionDrawing(
                thicknessMm: 140,
                coverMm: 20,
                barDiaMm: 10,
                spacingMm: 150,
                spanMm: 6000,
                beamWidthMm: 250,
                beamDepthMm: 600,
                type: SlabSectionType.paneled,
                verticalScale: 3.3,
                paper: true,
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/slab_section_paneled.png'),
    );
  });
}
