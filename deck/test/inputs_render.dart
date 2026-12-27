// A picture of the inputs screen, drawn from a project that was written to a
// file and read back.
//
// This file is deliberately not named *_test.dart, so `flutter test` does not
// run it and it is not part of the gate: a render that goes wrong must not be
// able to hold a build. The workflow runs it with --update-goldens and uploads
// the PNG, which is what a report carries. What the picture shows is the
// wiring - the numbers come from a project file, not from mock data.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/project_store.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(
            Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('the inputs screen on his own numbers', (WidgetTester t) async {
    t.view.physicalSize = const Size(1200, 1500);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    // Written to a folder on disk, then read back by a second store: the same
    // path the phone takes, so the picture cannot come from mock data.
    //
    // All of it runs inside runAsync. Real file IO awaited inside testWidgets
    // never completes - the test's fake clock does not let it - and that is what
    // timed this render out after ten minutes.
    late final Directory root;
    late final Project loaded;
    await t.runAsync(() async {
      root = await Directory.systemTemp.createTemp('astruct_render');
      final ProjectStore writer = ProjectStore(root: root);
      final Project p = await writer.create('مبنى سكني نموذجي');
      p.setValue('cover', 'slab', 20);
      p.setValue('cover', 'beam', 25);
      p.setValue('cover', 'column', 25);
      p.setValue('cover', 'footing', 50);
      p.setValue('cover', 'fireHours', 2);
      p.setValue('cover', 'aggregateSize', 20);
      p.setValue('cover', 'aggregate', 'carbonate');
      p.setValue('cover', 'exposure', 'carbonation');
      p.setValue('cover', 'slabThickness', 140);
      p.setValue('beam', 'width', 250);
      p.setValue('cover', 'columnLeast', 300);
      await writer.save(p);
      writer.dispose();

      final ProjectStore reader = ProjectStore(root: root);
      loaded = (await reader.list()).first;
      reader.dispose();
    });
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            body: InputsScreen(
              inputs: ProjectInputs(
                project: loaded,
                beamWidthMm: loaded.number('beam', 'width', 250),
                columnLeastDimensionMm:
                    loaded.number('cover', 'columnLeast', 300),
              ),
            ),
          ),
        ),
      ),
    );
    // No pumpAndSettle: a blinking cursor or a looping decoration never
    // settles and the render step would hang instead of drawing.
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/inputs_screen_ar.png'),
    );
  });
}
