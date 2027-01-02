// A save that fails on his phone leaves a record, and the bar says why.
//
// The user saw «الحفظ مكملش» on the tie_beams page and the widget test does not
// reproduce it: the test drives the store against a temporary folder, the phone
// drives it against the folder the platform hands the app, and that folder is
// the one thing that is not the same in the two runs. A sentence he has already
// closed is not evidence. The fault file is.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_version.dart';
import 'package:astruct/diagnostics/crash_log.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/save_banner.dart';

const StorageFailure _failure = StorageFailure(
  'save Villa 04',
  '/data/user/0/com.astruct/files/villa.json',
  'FileSystemException: write failed, errno = 28 (No space left on device)',
);

void main() {
  test('a save that fails is in the fault file, with its step, path, cause and '
      'build', () async {
    final Directory dir = Directory.systemTemp.createTempSync('astruct-faults');
    addTearDown(() => dir.deleteSync(recursive: true));
    CrashLog.overridePath = '${dir.path}/faults.txt';
    addTearDown(() => CrashLog.overridePath = null);

    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    state.lastSave = SaveResult.failed(_failure);

    await CrashLog.pending;
    final String written = File(CrashLog.overridePath!).readAsStringSync();

    expect(written, contains('save Villa 04'),
        reason: 'the fault line does not name the step that failed');
    expect(written, contains('villa.json'),
        reason: 'the fault line does not name the path the app tried');
    expect(written, contains('No space left on device'),
        reason: 'the fault line does not keep the platform\'s own words');
    expect(written, contains(installedStamp),
        reason: 'the fault line does not say which build it came from');
  });

  testWidgets('the bar says the step and the cause without a tap', (
    WidgetTester tester,
  ) async {
    final Directory dir = Directory.systemTemp.createTempSync('astruct-faults');
    addTearDown(() => dir.deleteSync(recursive: true));
    CrashLog.overridePath = '${dir.path}/faults.txt';
    addTearDown(() => CrashLog.overridePath = null);

    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    state.lastSave = SaveResult.failed(_failure);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          home: const Scaffold(body: SaveBanner()),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('save Villa 04'), findsOneWidget,
        reason: 'the bar does not name the step that failed');
    expect(find.textContaining('No space left on device'), findsOneWidget,
        reason: 'the bar does not keep the platform\'s own words on the bar');
    expect(find.text('Details'), findsNothing,
        reason: 'the reason is behind a tap again');
  });
}
