@Tags(['golden'])
library;

// The beam screens before anything can be designed: what a line says when a
// project has not entered the grades, and when it has the grades but no loads.
//
// These are the sentences a reader meets first, on a project that is half
// entered, so they are the ones that must not be English.
//   flutter test test/zz_beam_missing_shot_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/beam_line_screen.dart';
import 'package:astruct/beams_screen.dart';
import 'package:astruct/building_model.dart';

import 'app_frame.dart' show appFrame, enterCover, enterSurvey;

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
  tearDown(() => AppState.instance.project = null);

  Future<void> shoot(WidgetTester t, Widget screen, String name) async {
    t.view.physicalSize = const Size(360 * 3, 900 * 3);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: appFrame(screen, language: 'ar', brightness: Brightness.light),
      ),
    );
    await t.pumpAndSettle();
    t.takeException();
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('page')),
    );
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final d = Directory('/downloads/beams-ar');
      if (!d.existsSync()) d.createSync(recursive: true);
      final path = '${d.path}/$name';
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('beam missing: $path ${image.width}x${image.height}');
    });
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('a line with no grades', (t) async {
    AppState.instance.startProjectIfNone('no grades');
    enterSurvey();
    await shoot(t, BeamLineScreen(line: _model().beamLines.first, model: _model()),
        'line-no-grades.png');
  });

  testWidgets('a line with grades and no loads', (t) async {
    AppState.instance.startProjectIfNone('no loads');
    enterSurvey();
    enterCover();
    AppState.instance.touch('slab', 'fcu', 30.0);
    AppState.instance.touch('slab', 'fy', 400.0);
    AppState.instance.touch('slab', 'barDia', 10.0);
    await shoot(t, BeamLineScreen(line: _model().beamLines.first, model: _model()),
        'line-no-loads.png');
  });

  testWidgets('the beams list with refused lines', (t) async {
    AppState.instance.startProjectIfNone('list no loads');
    enterSurvey();
    enterCover();
    AppState.instance.touch('slab', 'fcu', 30.0);
    AppState.instance.touch('slab', 'fy', 400.0);
    await shoot(t, const BeamsScreen(), 'list-no-loads.png');
  });
}

BuildingModel _model() =>
    BuildingModel(xSpans: const [5, 5, 5], ySpans: const [6, 6]);
