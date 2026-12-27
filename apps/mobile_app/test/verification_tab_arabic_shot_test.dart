@Tags(['golden'])
library;

// The stair's VERIFICATION tab on its own, in Arabic.
//
// The tab is the answer to "what did the engine check, and what does the code
// make me test on site". It is photographed apart from the screen so the rows
// can be read at full size without hunting for them down nine pages of drawing.
// The stair is entered first: a tab shot on an empty project shows a sheet with
// nothing in it and proves nothing about the rows.
//   flutter test test/verification_tab_arabic_shot_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/stair_engine.dart';
import 'package:astruct/stair_space.dart';
import 'package:astruct/stairs_project.dart';
import 'package:astruct/verification/element_checks.dart';
import 'package:astruct/verification/verification_tab.dart';

import 'app_frame.dart';

Future<void> _loadFonts() async {
  for (final e in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'NotoSansMath': 'assets/fonts/NotoSansMath-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key);
    l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('the stair site tests in Arabic', (t) async {
    t.view.physicalSize = const Size(1080, 3200);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);

    enterDesignInputs();
    final project = StairsProject(
      space: const StairSpaceInput(
        floorHeightMm: 3100,
        openingLengthMm: 4200,
        openingWidthMm: 2600,
        unitsPerFloor: 2,
      ),
      base: const StairInput(fy: 400, fcu: 30, coverMm: 25),
    );
    StairsProject.shared = project;

    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: appFrame(
          Builder(
            builder: (context) => Scaffold(
              body: SingleChildScrollView(
                child: VerificationTab(
                  sheet: stairVerification(project.design, project.detail),
                  siteTestsOpen: false,
                  onToggleSiteTests: () {},
                ),
              ),
            ),
          ),
          language: 'ar',
        ),
      ),
    );
    await t.pumpAndSettle();
    t.takeException();

    final scroll = find.byType(Scrollable);
    for (var step = 0; step < 1; step++) {
      if (step > 0 && scroll.evaluate().isNotEmpty) {
        await t.drag(scroll.first, const Offset(0, -1100));
        await t.pumpAndSettle();
        t.takeException();
      }
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('page')),
      );
      // The section runs a fade when it opens, and a test that ends with a
      // pending timer fails on the invariant rather than on the picture.
      await t.pump(const Duration(seconds: 3));
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('/downloads/verify-ar');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final path = "${dir.path}/tab-$step.png";
        File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
        // ignore: avoid_print
        print('verification tab: $path ${image.width}x${image.height}');
      });
    }
  });

  testWidgets('the stair site tests in Arabic', (t) async {
    t.view.physicalSize = const Size(1080, 3200);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);

    enterDesignInputs();
    final project = StairsProject(
      space: const StairSpaceInput(
        floorHeightMm: 3100,
        openingLengthMm: 4200,
        openingWidthMm: 2600,
        unitsPerFloor: 2,
      ),
      base: const StairInput(fy: 400, fcu: 30, coverMm: 25),
    );
    StairsProject.shared = project;

    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('site'),
        child: appFrame(
          Builder(
            builder: (context) => Scaffold(
              body: SingleChildScrollView(
                child: VerificationTab(
                  sheet: stairVerification(project.design, project.detail),
                  siteTestsOpen: true,
                  onToggleSiteTests: () {},
                ),
              ),
            ),
          ),
          language: 'ar',
        ),
      ),
    );
    await t.pumpAndSettle();
    t.takeException();

    final scroll = find.byType(Scrollable);
    for (var step = 0; step < 3; step++) {
      if (step > 0 && scroll.evaluate().isNotEmpty) {
        await t.drag(scroll.first, const Offset(0, -900));
        await t.pumpAndSettle();
        t.takeException();
      }
      // The section fades in when it opens, and a test that ends on a pending
      // timer fails on the invariant rather than on the picture.
      await t.pump(const Duration(seconds: 3));
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('site')),
      );
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('/downloads/verify-ar');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final path = '${dir.path}/site-$step.png';
        File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
        // ignore: avoid_print
        print('site tests: $path ${image.width}x${image.height}');
      });
    }
  });
}
