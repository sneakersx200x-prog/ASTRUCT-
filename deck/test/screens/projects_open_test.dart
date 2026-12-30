// The door out of the projects list: pressing a row's Open opens that project.
//
// The building patch moved the create form into a sheet and made the row open
// on a press, and its author was not sure the press still reaches the handler
// after the move. This is the check for that doubt: a stored project, a list,
// one tap on Open, and the app has that project open with its numbers on the
// page.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/projects_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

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
    await l.load();
  }
}

class _MemoryFiles implements ProjectFiles {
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
  Future<void> write(String name, String contents) async => held[name] = contents;

  void put(Project p) => held['${p.id}.json'] = jsonEncode(p.toJson());
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('Open on a project row opens that project', (WidgetTester tester) async {
    final _MemoryFiles files = _MemoryFiles();
    final ProjectStore store = ProjectStore(files: files);
    final (Project villa, _) = await store.create('فيلا ٠٦');
    villa.put(StorageKey.modelXSpans, <double>[5, 5]);
    villa.put(StorageKey.modelYSpans, <double>[6, 6]);
    villa.put(StorageKey.modelFloors, 3);
    files.put(villa);

    final AppState state = AppState(
      isAr: true,
      webFonts: false,
      store: ProjectStore(files: files),
    );
    addTearDown(state.dispose);
    expect(state.project, isNull, reason: 'the test starts with nothing open');

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: Builder(
          builder: (BuildContext context) {
            final AppState s = AppScope.of(context);
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(Brightness.dark, isAr: s.isAr, webFonts: false),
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
    await tester.pump(const Duration(milliseconds: 400));

    final Finder open = find.text('افتح');
    expect(open, findsOneWidget, reason: 'the row for the stored project is not '
        'on the page, so the tap below would land on nothing');
    await tester.tap(open);
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      state.project,
      isNotNull,
      reason: 'the Open button on the row did nothing: the press is not reaching '
          'the handler',
    );
    expect(state.project!.name, 'فيلا ٠٦');
  });
}
