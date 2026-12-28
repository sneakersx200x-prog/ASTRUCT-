import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:astruct/diagnostics/project_transfer.dart';
import 'package:astruct/diagnostics/version_sheet.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_export.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/export_file.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/update/check_log.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pictures of the export, and of the question it asks before it replaces
/// anything. A state nobody can reach is not evidence, so each is driven by the
/// real widget with the answer that state gives.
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

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> files = <String, String>{};

  @override
  String get path => '/memory';

  @override
  Future<void> delete(String name) async => files.remove(name);

  @override
  Future<bool> exists(String name) async => files.containsKey(name);

  @override
  Future<List<String>> names() async => files.keys.toList();

  @override
  Future<String> read(String name) async => files[name]!;

  @override
  Future<void> write(String name, String contents) async {
    files[name] = contents;
  }
}

Project _p(String id, String name, {DateTime? modified}) => Project(
      name: name,
      id: id,
      created: DateTime(2026, 12, 1),
      modified: modified ?? DateTime(2026, 12, 20, 10),
    )..modules['model'] = <String, dynamic>{'floors': 4};

void main() {
  setUpAll(_loadFonts);

  final GlobalKey shot = GlobalKey();
  late _MemoryFiles files;
  late ProjectStore store;

  setUp(() {
    files = _MemoryFiles();
    store = ProjectStore(files: files);
  });

  Future<void> open(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final AppState state = AppState(isAr: true, webFonts: false, store: store);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: RepaintBoundary(
          key: shot,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
            darkTheme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
            themeMode: ThemeMode.dark,
            home: Builder(
              builder: (BuildContext c) => Scaffold(
                backgroundColor: const Color(0xFF101014),
                body: Center(
                  child: SizedBox(
                    width: 330,
                    child: Card(
                      color: const Color(0xFF18181D),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> shoot(WidgetTester tester, String path) async {
    final Directory out = Directory(File(path).parent.path);
    if (!out.existsSync()) {
      markTestSkipped('no ${out.path} on this machine');
      return;
    }
    await tester.runAsync(() async {
      final RenderRepaintBoundary boundary =
          tester.renderObject<RenderRepaintBoundary>(find.byKey(shot));
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final ByteData? bytes =
          await image.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  testWidgets('the two buttons, after a successful export',
      (WidgetTester tester) async {
    await store.writeAsIs(_p('a', 'عمارة النيل'));
    await store.writeAsIs(_p('b', 'فيلا المعادي'));
    await open(
      tester,
      ProjectTransfer(
        store: store,
        now: DateTime(2026, 12, 28, 11, 5),
        save: (String name, String text) async =>
            const ExportResult(ExportPlace.downloads),
        pick: () async => const PickedText.cancelled(),
      ),
    );
    await tester.tap(find.text('صدّر كل المشاريع'));
    await tester.pumpAndSettle();
    await shoot(tester, '/downloads/project_export_ar.png');
  });

  testWidgets('the question before an older file replaces his copy',
      (WidgetTester tester) async {
    await store.writeAsIs(_p('a', 'عمارة النيل', modified: DateTime(2026, 12, 25)));
    final Project older = _p('a', 'عمارة النيل', modified: DateTime(2026, 12, 2));
    await open(
      tester,
      ProjectTransfer(
        store: store,
        save: (String name, String text) async =>
            const ExportResult(ExportPlace.downloads),
        pick: () async => PickedText(encodeAll(<Project>[older])),
      ),
    );
    await tester.tap(find.text('استورد مشاريع'));
    await tester.pumpAndSettle();
    await shoot(tester, '/downloads/project_import_confirm_ar.png');
  });

  testWidgets('the sheet, with the two buttons in it',
      (WidgetTester tester) async {
    await store.writeAsIs(_p('a', 'عمارة النيل'));
    await open(
      tester,
      SizedBox(
        height: 520,
        child: VersionSheet(
          lastCheck: () async => LastCheck(
            at: DateTime(2026, 12, 28, 11, 5),
            ok: true,
          ),
        ),
      ),
    );
    await shoot(tester, '/downloads/version_sheet_transfer_ar.png');
  });
}
