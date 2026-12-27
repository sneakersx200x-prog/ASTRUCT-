import 'dart:io';

import 'package:astruct/diagnostics/crash_log.dart';
import 'package:astruct/update/installed_app.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/update/download_report.dart';
import 'package:astruct/update/install_apk.dart';
import 'package:astruct/update/release_manifest.dart';
import 'package:astruct/update/update_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The notice's failure paths, on screen.
///
/// A download that fails has to say why in words he can act on: no signal is
/// his to fix by moving, no room is his to fix by clearing something, and a 404
/// is ours to fix by publishing the asset. The widget is driven with an
/// injected downloader and installer, so no network and no phone is involved.
ReleaseInfo _release({String sha = 'e', String page = 'https://example.test/r'}) =>
    ReleaseInfo(
      version: '9.0.0',
      build: 99,
      downloadUrl: 'https://example.test/astruct.apk',
      sha256: sha.length == 64 ? sha : '',
      size: 1024,
      pageUrl: page,
    );

Future<void> _pump(WidgetTester tester, Widget child,
    {bool arabic = false}) async {
  final AppState state = AppState(isAr: arabic, webFonts: false);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: arabic, webFonts: false),
        darkTheme: AppTheme.build(Brightness.dark, isAr: arabic, webFonts: false),
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: Builder(
            builder: (BuildContext c) => Center(
              child: ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: c,
                  barrierDismissible: false,
                  builder: (_) => child,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    // No folder to make: a widget test's clock is not the real one, and a
    // record whose file cannot be written costs the line, not the test.
    CrashLog.overridePath =
        '${Directory.systemTemp.path}/astruct-notice-faults.txt';
    addTearDown(() => CrashLog.overridePath = null);
  });

  testWidgets('a download with no room says so, and offers a retry',
      (WidgetTester tester) async {
    await _pump(
      tester,
      UpdateNotice(
        release: _release(sha: 'e' * 64),
        download: (String url,
                {required void Function(int, int) onProgress,
                String expectedSha256 = '',
                int expectedSize = 0}) async =>
            const DownloadResult.failed(DownloadFailure.disk),
      ),
    );
    expect(find.text('Update available'), findsOneWidget);
    expect(find.text('Install'), findsOneWidget);

    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();

    expect(find.text('No room on the phone for it.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);
  });

  testWidgets('a download that arrives wrong is logged as a digest mismatch',
      (WidgetTester tester) async {
    await _pump(
      tester,
      UpdateNotice(
        release: _release(sha: 'e' * 64),
        download: (String url,
                {required void Function(int, int) onProgress,
                String expectedSha256 = '',
                int expectedSize = 0}) async =>
            const DownloadResult.failed(DownloadFailure.corrupt, 'sha256 abc'),
      ),
    );
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    // Four different problems that all look like "the update failed": a digest
    // that does not match, a file that stopped short, a release with no digest,
    // and a 404. A phone in his hand is the only place they show up, so the
    // reason is kept apart.
    expect(
      CrashLog.recent.map((CrashEntry e) => e.message).join('\n'),
      contains('digest mismatch'),
    );
  });

  testWidgets('nothing is downloaded until he taps Install',
      (WidgetTester tester) async {
    var downloads = 0;
    await _pump(
      tester,
      UpdateNotice(
        release: _release(sha: 'e' * 64),
        download: (String url,
                {required void Function(int, int) onProgress,
                String expectedSha256 = '',
                int expectedSize = 0}) async {
          downloads++;
          return const DownloadResult.done('/tmp/astruct-update.apk');
        },
      ),
    );
    // The notice opens on the two builds and offers; it does not start.
    expect(find.text('Install'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);
    expect(downloads, 0, reason: 'his data is spent only when he says so');

    // And "Later" is a real way out, not a decoration.
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(downloads, 0);
    expect(find.text('Update available'), findsNothing);
  });

  testWidgets('the notice refuses to draw itself over the build he is running',
      (WidgetTester tester) async {
    // The state the first screenshot showed: a release whose build is the one
    // on the phone. Whatever the caller hands it, this must not appear - two
    // identical numbers under the words "a new version" is a lie.
    await _pump(
      tester,
      UpdateNotice(
        // The release the phone is already on: same name, same build.
        release: const ReleaseInfo(
          version: '1.0.0',
          build: 41,
          downloadUrl: 'https://example.test/a.apk',
          sha256: '',
        ),
        installed: const InstalledBuild('1.0.0', 41),
      ),
    );
    expect(find.text('Update available'), findsNothing);
    expect(find.text('Install'), findsNothing);
    // The button that opened the dialog is still there: the screen is not blank,
    // the notice simply has nothing to say.
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a failed install hands him the release page instead',
      (WidgetTester tester) async {
    await _pump(
      tester,
      UpdateNotice(
        release: _release(sha: 'e' * 64),
        download: (String url,
                {required void Function(int, int) onProgress,
                String expectedSha256 = '',
                int expectedSize = 0}) async =>
            const DownloadResult.done('/tmp/astruct-update.apk'),
        install: (String path) async => InstallOutcome.needsPermission,
      ),
    );

    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();

    expect(find.text('Open settings to allow install'), findsOneWidget);
    expect(find.text('Download from the page'), findsOneWidget);
  });

  testWidgets('a release published without a hash can only be closed',
      (WidgetTester tester) async {
    await _pump(tester, UpdateNotice(release: _release(sha: '')));

    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
    expect(
      find.textContaining('published without a usable hash'),
      findsOneWidget,
    );
  });
}
