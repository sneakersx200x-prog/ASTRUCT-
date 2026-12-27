@Tags(<String>['golden'])
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _fonts() async {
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
    await l.load();
  }
}

Widget _app(ProjectInputs inputs) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: InputsScreen(inputs: inputs)),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _fonts();
  });

  testWidgets('inputs, soil held', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(_app(ProjectInputs(
      project: Project(name: 'فيلا ٣', modules: <String, Map<String, dynamic>>{
        'soil': <String, dynamic>{'bearing': 250.0, 'foundingDepth': 1.5},
      }),
      beamWidthMm: 250,
      columnLeastDimensionMm: 300,
    )));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(find.text('التربة'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inputs_soil.png'));
  });

  testWidgets('inputs, nothing entered', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(_app(const ProjectInputs.empty()));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(find.text('التربة'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inputs_soil_empty.png'));
  });
}
