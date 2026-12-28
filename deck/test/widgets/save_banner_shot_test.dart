import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/save_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The banner as he sees it when a save fails, with the details open.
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
  final GlobalKey shot = GlobalKey();

  testWidgets('a save that failed, with the details open',
      (WidgetTester tester) async {
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.lastSave = const SaveResult.failed(
      StorageFailure(
        'save عمارة النيل',
        '/data/user/0/com.example.rc_design_suite_app/app_flutter/projects',
        'ENOSPC: no space left on device',
      ),
    );
    tester.view.physicalSize = const Size(1170, 700);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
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
            home: const Scaffold(
              backgroundColor: Color(0xFF101014),
              body: Column(children: <Widget>[SaveBanner()]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('تفاصيل'));
    await tester.pumpAndSettle();

    final Directory out = Directory('/downloads');
    if (!out.existsSync()) {
      markTestSkipped('no /downloads on this machine');
      return;
    }
    await tester.runAsync(() async {
      final RenderRepaintBoundary b =
          tester.renderObject<RenderRepaintBoundary>(find.byKey(shot));
      final ui.Image image = await b.toImage(pixelRatio: 3);
      final ByteData? bytes =
          await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/save_failed_ar.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
