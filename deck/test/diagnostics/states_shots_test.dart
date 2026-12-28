import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:astruct/diagnostics/version_sheet.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/update/apk_signature.dart';
import 'package:astruct/update/check_log.dart';
import 'package:astruct/update/download_report.dart';
import 'package:astruct/update/install_apk.dart';
import 'package:astruct/update/release_check.dart';
import 'package:astruct/update/release_manifest.dart';
import 'package:astruct/update/update_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pictures of the states that are hard to reach on a phone: a repository with
/// no release, a connection that failed, nothing newer, and a file signed by
/// another key.
///
/// A screenshot of a state nobody can produce is not evidence, so each one is
/// drawn by the real widget from the answer that state gives.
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

  LastCheck at({bool ok = false, String? failure, String? version}) => LastCheck(
        at: DateTime(2026, 12, 28, 3, 12),
        ok: ok,
        failure: failure,
        version: version,
        source: 'app',
      );

  Future<void> open(WidgetTester tester, Widget Function() sheet) async {
    tester.view.physicalSize = const Size(1170, 2532); // 390 x 844 at 3x
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final AppState state = AppState(isAr: true, webFonts: false);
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
                child: ElevatedButton(
                  onPressed: () => showDialog<void>(
                    context: c,
                    barrierDismissible: false,
                    builder: (_) => sheet(),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    // A fixed pump, not pumpAndSettle: an indeterminate bar never settles, and
    // a test that waits for one hangs instead of failing.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> shoot(WidgetTester tester, String path) async {
    // The pictures are written to the folder the phone screenshots live in. CI
    // has no such folder and is not the place these are looked at, so the test
    // says it did not run there instead of failing a build for a missing path.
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

  testWidgets('the sheet with a repository that has no release',
      (WidgetTester tester) async {
    await open(
      tester,
      () => _sheetWith(at(failure: CheckFailure.notFound)),
    );
    await shoot(tester, '/downloads/version_sheet_norelease_ar.png');
  });

  testWidgets('the sheet with a connection that failed',
      (WidgetTester tester) async {
    await open(
      tester,
      () => _sheetWith(at(failure: CheckFailure.noNetwork)),
    );
    await shoot(tester, '/downloads/version_sheet_offline_ar.png');
  });

  testWidgets('the sheet with nothing newer', (WidgetTester tester) async {
    await open(tester, () => _sheetWith(at(ok: true)));
    await shoot(tester, '/downloads/version_sheet_none_ar.png');
  });

  testWidgets('a file signed by another key', (WidgetTester tester) async {
    final ReleaseInfo release = ReleaseInfo.read(
      '{"tag_name":"deck-1.0-45","assets":[{"name":"ASTRUCT-deck-1.0-45.apk",'
      '"size":22350493,"browser_download_url":"https://example.test/a.apk",'
      '"digest":"sha256:${'e' * 64}"}]}',
    ).release!;
    await open(
      tester,
      () => UpdateNotice(
        release: release,
        download: (String url,
                {required void Function(int, int) onProgress,
                String expectedSha256 = '',
                int expectedSize = 0}) async =>
            const DownloadResult.done('/tmp/astruct-update.apk'),
        signatureOf: (String path) async => ApkSignature.other,
        install: (String path) async => InstallOutcome.started,
      ),
    );
    await tester.tap(find.text('تثبيت'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await shoot(tester, '/downloads/update_wrongkey_ar.png');
  });
}

/// The real sheet, with the last-check line given an answer.
Widget _sheetWith(LastCheck last) =>
    VersionSheet(lastCheck: () async => last);
