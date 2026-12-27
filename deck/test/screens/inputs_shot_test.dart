@Tags(<String>['golden'])
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

void main() {
  testWidgets('inputs shot', (WidgetTester tester) async {
    await _fonts();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final AppState s = AppState(webFonts: false)..isAr = true;
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        // The app turns the debug ribbon off in app.dart; the shot does the same,
        // otherwise the ribbon covers the first word of the title.
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: InputsScreen(inputs: ProjectInputs.empty())),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/inputs_ar.png'));
  });
}
