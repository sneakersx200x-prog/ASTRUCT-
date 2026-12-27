@Tags(['golden'])
library;

// The beam line screen in Arabic, on a seismic beam: the seismic stirrup table
// and the design rows are the sentences a reader meets in English.
//
// Written to /downloads/beams-ar/. The project is entered, not empty: a shot of
// a screen with no beam on it proves the empty state and nothing else.
//   flutter test test/beam_line_arabic_shot_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/beam_line_screen.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/project_store.dart';
import 'package:astruct/seismic_engine.dart';
import 'package:astruct/seismic_project.dart';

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
  tearDown(() => AppState.instance.project = null);

  testWidgets('the beam line screen in Arabic', (t) async {
    AppState.instance.project = Project(
      name: 'beam line shot',
      modules: {
        'beams': {'seismic': 'seismic'},
        kSeismicModule: {
          kSeismicInputKey: encodeSeismicInput(
            SeismicInput(
              place: 'Cairo',
              agG: 0.15,
              spectralType: SpectralType.type1,
              soil: SoilClass.c,
              importance: ImportanceGroup.ii,
              use: BuildingUse.residential,
              system: StructuralSystem.momentFrames,
              ductility: DuctilityLevel.limited,
            ),
          ),
        },
      },
    );
    enterDesignInputs();
    t.view.physicalSize = const Size(360 * 3, 3000 * 3);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final m = BuildingModel(xSpans: const [5, 5, 5], ySpans: const [6, 6]);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: appFrame(
          BeamLineScreen(line: m.beamLines.first, model: m),
          language: 'ar',
          brightness: Brightness.light,
        ),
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
      final dir = Directory('/downloads/beams-ar');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final path = '${dir.path}/line.png';
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('beam line: $path ${image.width}x${image.height}');
    });
    // The screen's own timers outlive the frame that was photographed; they are
    // drained here rather than left for the binding to complain about after the
    // tree is gone.
    await t.pump(const Duration(seconds: 2));
  });
}
