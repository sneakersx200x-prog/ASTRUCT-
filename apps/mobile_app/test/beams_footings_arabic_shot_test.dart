@Tags(['golden'])
library;

// Two more sheets in Arabic, to see the reason lines the generator prints.
//
// The card is one generator, but the notes come from three engines and the
// break shows in the content: a clause line that fits under one row can wrap
// under the next.
//   flutter test test/beams_footings_arabic_shot_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/beams_screen.dart';
import 'package:astruct/footing_screen.dart';

import 'app_frame.dart' show appFrame, enterSurvey, enterFootingsFromModel;
import 'small_project_fixture.dart';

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
  setUp(installSmallProject);
  tearDown(clearSmallProject);

  Future<void> boot(WidgetTester t, Widget screen, {double height = 3200}) async {
    t.view.physicalSize = Size(1080, height);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: appFrame(screen, language: 'ar'),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> shoot(WidgetTester t, String name) async {
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('page')),
    );
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      expect(bytes, isNotNull);
      final d = Directory('/downloads/sheets-ar');
      if (!d.existsSync()) d.createSync(recursive: true);
      final path = '${d.path}/$name';
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('sheet: $path ${image.width}x${image.height}');
    });
  }

  testWidgets('beams sheet in Arabic', (t) async {
    await boot(t, const BeamsScreen());
    await shoot(t, 'beams.png');
  });

  testWidgets('footing sheet in Arabic', (t) async {
    // The footings are seeded from the model's own columns, the way the app
    // does it when the survey is entered: a sheet with no footing in it refuses
    // before it prints a single reason line.
    // The survey and the soil: a footing sheet without them names what is
    // missing and prints no reason line at all.
    enterSurvey();
    enterFootingsFromModel();
    AppState.instance.touch('footings', 'haunchSingle', 400.0);
    AppState.instance.touch('footings', 'haunchCombined', 300.0);
    await boot(t, const FootingScreen());
    await shoot(t, 'footing.png');
  });
}
