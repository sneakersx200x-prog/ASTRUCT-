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

    // The form is a sheet now, not a block on the page: the page's first screen
    // is the list a man opens it for, and the nine fields arrive when he asks
    // for them. So the journey starts by pressing the button that opens it.
    //
    // The sheet slides in over several frames. One pump of 400ms puts the
    // clock past the animation but renders a single frame at its start, and a
    // single frame at its start has the sheet entirely below the screen: the
    // first run of this test typed into fields that were 816px down on an
    // 800px phone and pressed a Create button no finger could reach. Pumping
    // the frames the animation actually takes is what makes the sheet the
    // sheet the phone shows.
    final Finder newProject = find.text('مشروع جديد').last;
    await t.ensureVisible(newProject);
    await t.tap(newProject);
    for (int i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(TextField), findsWidgets,
        reason: 'the new-project sheet opened and carries no field to name the '
            'project in');
    expect(t.getRect(find.text('إنشاء').last).bottom, lessThan(800),
        reason: 'Create is off the bottom of a 360x800 phone, so the button '
            'cannot be pressed');

    await t.enterText(find.byType(TextField).first, 'فيلا ٠٤');
    await t.pump();
    // The write is real file IO, and real file IO does not run on the test's
    // fake clock: pressing the button and then waiting on the fake clock left
    // a `.tmp` file behind and no project. The press and the wait happen in
    // the real zone, so the file the phone writes is a file the test can see.
    await t.runAsync(() async {
      await t.tap(find.text('إنشاء').last);
      for (int i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await t.pump(const Duration(milliseconds: 600));

    final List<File> written = dir
        .listSync()
        .whereType<File>()
        .where((File f) => f.path.endsWith('.json'))
        .toList();
    print('FILES ${written.map((File f) => f.uri.pathSegments.last).toList()} '
        'open=${state.project?.name} saveOk=${state.lastSave?.ok} '
        'fail=${state.lastSave?.failure?.cause}');
    expect(written, isNotEmpty,
        reason: 'Create wrote no project file on the phone');
    expect(state.project?.name, 'فيلا ٠٤',
        reason: 'Create made a project and did not open it');

    state.setNav('dashboard');
    await t.pump(const Duration(milliseconds: 400));
    print('DASH project=${state.project?.name}');
    expect(state.project?.name, 'فيلا ٠٤',
        reason: 'the project closed itself on the way to the dashboard');
  });
}
