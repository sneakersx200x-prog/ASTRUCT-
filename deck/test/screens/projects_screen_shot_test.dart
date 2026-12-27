// المشاريع photographed from inside the app: the phone's own frame, the app's
// theme and fonts, a real store on a folder in /tmp, and a project open.
//
// Three states are recorded because they are the three things he hit: a project
// created and saved (the confirmation line), a project open with the building
// behind it (the model line), and a save that failed (the banner that stays).
@Tags(<String>['golden'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/projects_screen.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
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
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

/// The folder, in memory: no disk, so every read completes on the next
/// microtask and the screen's first frame is the frame the golden records.
class _MemoryFiles implements ProjectFiles {
  _MemoryFiles({this.refuseWrites = false});

  bool refuseWrites;
  final Map<String, String> held = <String, String>{};

  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async {
    if (refuseWrites) throw const FileSystemException('no space left on device');
    held[name] = contents;
  }

  void put(Project p) => held['${p.id}.json'] = jsonEncode(p.toJson());
}

/// A file layer that refuses every write, the way a full disk does.
class _RefusingFiles implements ProjectFiles {
  _RefusingFiles(this.inner);
  final ProjectFiles inner;

  @override
  String get path => inner.path;
  @override
  Future<void> delete(String name) => inner.delete(name);
  @override
  Future<bool> exists(String name) => inner.exists(name);
  @override
  Future<List<String>> names() => inner.names();
  @override
  Future<String> read(String name) => inner.read(name);
  @override
  Future<void> write(String name, String contents) async {
    throw const FileSystemException('no space left on device');
  }
}

void main() {
  setUpAll(_loadFonts);

  late _MemoryFiles files;

  setUp(() {
    files = _MemoryFiles();
  });

  Future<void> shoot(
    WidgetTester t,
    String name, {
    required AppState state,
    Size size = const Size(390, 844),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    addTearDown(state.dispose);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: Builder(
          builder: (BuildContext context) {
            final AppState s = AppScope.of(context);
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              themeMode: s.themeMode,
              theme: AppTheme.build(Brightness.light, isAr: s.isAr, webFonts: false),
              darkTheme: AppTheme.build(Brightness.dark, isAr: s.isAr, webFonts: false),
              builder: (BuildContext context, Widget? child) => Directionality(
                textDirection: s.isAr ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              ),
              home: const Scaffold(body: SafeArea(child: ProjectsScreen())),
            );
          },
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('projects, Arabic, one open, one not', (WidgetTester t) async {
    final ProjectStore store = ProjectStore(files: files);
    final (Project villa, _) = await store.create('فيلا ٠٤');
    villa.setValue('model', 'xSpans', <double>[5, 5, 5]);
    villa.setValue('model', 'ySpans', <double>[6, 6]);
    villa.setValue('model', 'floors', 5);
    await store.save(villa);
    final (Project other, _) = await store.create('عمارة المعادي');
    expect(other.id, isNot(villa.id));

    final AppState state = AppState(
      isAr: true,
      webFonts: false,
      store: ProjectStore(files: files),
    );
    final Project opened = await state.store.read('${villa.id}.json');
    state.openProject(opened);
    await shoot(t, 'projects_ar_open', state: state);
  });

  testWidgets('projects, Arabic, a save that failed', (WidgetTester t) async {
    files.refuseWrites = true;
    final AppState state = AppState(
      isAr: true,
      webFonts: false,
      store: ProjectStore(files: files),
    );
    await state.createProject('فيلا ٠٥');
    await shoot(t, 'projects_ar_save_failed', state: state);
  });

  testWidgets('projects, Arabic, a failed save with the details open', (WidgetTester t) async {
    files.refuseWrites = true;
    final AppState state = AppState(
      isAr: true,
      webFonts: false,
      store: ProjectStore(files: files),
    );
    await state.createProject('فيلا ٠٥');
    await shoot(t, 'projects_ar_save_failed_details', state: state);
    // The diagnostic is behind one tap, and it is the platform's own words.
    await t.tap(find.text('تفاصيل'));
    await t.pump(const Duration(milliseconds: 200));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/projects_ar_save_failed_open.png'),
    );
  });

  testWidgets('projects, Arabic, none yet', (WidgetTester t) async {
    final AppState state = AppState(
      isAr: true,
      webFonts: false,
      store: ProjectStore(files: files),
    );
    await shoot(t, 'projects_ar_empty', state: state);
  });
}
