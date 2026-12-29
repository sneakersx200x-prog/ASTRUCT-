import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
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
    final FontLoader l = FontLoader(e.key)
      ..addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  testWidgets('a project is made from the phone, and it opens', (WidgetTester t) async {
    final Directory dir = Directory.systemTemp.createTempSync('deckproj');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.dark,
      webFonts: false,
      store: ProjectStore(files: IoProjectFiles(dir)),
    );
    addTearDown(state.dispose);

    await t.pumpWidget(AppScope(
      state: state,
      child: Builder(builder: (BuildContext c) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const AppShell(),
        );
      }),
    ));
    await t.pump(const Duration(milliseconds: 300));

    print('TABS projects=${find.text('المشاريع').evaluate().length}');
    await t.tap(find.text('المشاريع').last);
    await t.pump(const Duration(milliseconds: 400));
    print('AFTER TAB nav=${state.navId} fields=${find.byType(TextField).evaluate().length}');

    await t.enterText(find.byType(TextField).first, 'فيلا ٠٤');
    await t.pump();
    await t.tap(find.text('إنشاء').last);
    await t.pump(const Duration(milliseconds: 600));
    // Real file IO does not run on the test's fake clock: let it land.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await t.pump(const Duration(milliseconds: 200));

    final List<File> written = dir.listSync().whereType<File>().toList();
    print('FILES ${written.map((File f) => f.uri.pathSegments.last).toList()} '
        'open=${state.project?.name} saveOk=${state.lastSave?.ok} '
        'fail=${state.lastSave?.failure?.cause}');

    state.setNav('dashboard');
    await t.pump(const Duration(milliseconds: 400));
    print('DASH project=${state.project?.name}');
  });
}
