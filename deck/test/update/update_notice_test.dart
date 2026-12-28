import 'dart:io';

import 'package:astruct/diagnostics/crash_log.dart';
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
    // The download starts by itself when the notice opens: the only tap left
    // for him is the one Android requires, on the install screen.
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
        verify: (String path) async => true,
      ),
    );
    await tester.pumpAndSettle();

    // The file arrived by itself; the one button left hands it to the installer.
    expect(find.text('Update ready'), findsOneWidget);
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();

    expect(find.text('Open settings to allow install'), findsOneWidget);
    expect(find.text('Download from the page'), findsOneWidget);
  });

  testWidgets('the file arrives by itself, and the ready state is one button',
      (WidgetTester tester) async {
    final List<String> installed = <String>[];
    await _pump(
      tester,
      UpdateNotice(
        release: _release(sha: 'e' * 64),
        download: (String url,
                {required void Function(int, int) onProgress,
                String expectedSha256 = '',
                int expectedSize = 0}) async =>
            const DownloadResult.done('/tmp/astruct-update.apk'),
        install: (String path) async {
          installed.add(path);
          return InstallOutcome.started;
        },
        verify: (String path) async => true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Update ready'), findsOneWidget);
    expect(find.text('Install'), findsOneWidget);
    expect(installed, isEmpty, reason: 'nothing is installed without his tap');

    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    expect(installed, <String>['/tmp/astruct-update.apk']);
  });

  testWidgets('a file that changed before the tap is never opened',
      (WidgetTester tester) async {
    var installs = 0;
    await _pump(
      tester,
      UpdateNotice(
        release: _release(sha: 'e' * 64),
        download: (String url,
                {required void Function(int, int) onProgress,
                String expectedSha256 = '',
                int expectedSize = 0}) async =>
            const DownloadResult.done('/tmp/astruct-update.apk'),
        install: (String path) async {
          installs++;
          return InstallOutcome.started;
        },
        // The cache is a place a file can change in: this is the phone saying
        // the bytes are no longer the published ones.
        verify: (String path) async => false,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();

    expect(installs, 0, reason: 'an unverified file is never handed over');
    expect(find.text('Retry'), findsOneWidget);
    expect(
      CrashLog.recent.map((CrashEntry e) => e.message).join('\n'),
      contains('digest mismatch'),
    );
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
