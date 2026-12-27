@Tags(['golden'])
library;

// The stair notes in Arabic, on the screen, scrolled to where they are.
//
// The notes are the sentences the engineer reads about his stair; they are not
// the drawing, so a picture of the drawing is not a picture of them.
//
// The stair is entered before it is photographed: a screen shot on an empty
// project says «not designed» in its own chip, and a picture of that proves the
// empty state and nothing about the notes. Written to /downloads/stairs-ar/.
//   flutter test test/stairs_notes_arabic_shot_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/stair_engine.dart';
import 'package:astruct/stair_space.dart';
import 'package:astruct/stairs_project.dart';
import 'package:astruct/stairs_screen.dart';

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

  testWidgets('the stair notes in Arabic', (t) async {
    t.view.physicalSize = const Size(1080, 3200);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);

    // A stair that exists: 3.10 m floor, 4.20 m of run, two flights, the
    // project's own cover and grades.
    enterDesignInputs();
    StairsProject.shared = StairsProject(
      space: const StairSpaceInput(
        floorHeightMm: 3100,
        openingLengthMm: 4200,
        openingWidthMm: 2600,
        unitsPerFloor: 2,
      ),
      base: const StairInput(fy: 400, fcu: 30, coverMm: 25),
    );

    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: appFrame(const StairsScreen(), language: 'ar'),
      ),
    );
    await t.pumpAndSettle();
    // The overflow this screen throws with a real stair entered is a defect of
    // its own; the picture is taken so the stripes can be located and fixed.
    t.takeException();

    final scroll = find.byType(Scrollable);
    for (var step = 0; step < 9; step++) {
      if (scroll.evaluate().isNotEmpty) {
        await t.drag(scroll.first, const Offset(0, -900));
        await t.pumpAndSettle();
        t.takeException();
      }
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('page')),
      );
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('/downloads/stairs-ar');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final path = '${dir.path}/notes-$step.png';
        File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
        // ignore: avoid_print
        print('stairs notes: $path ${image.width}x${image.height}');
      });
    }
  });
}
