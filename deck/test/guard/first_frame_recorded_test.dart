// Every screen's first frame is timed, in every build.
//
// The complaint is "it hangs", and the only place that number is true or false
// is the reader's phone: a widget test measures the test's own layout. So the
// app times the first frame of each screen itself, records it, and prints it on
// the diagnostics page - a picture he can send, with the numbers of the phone
// the complaint came from.
//
// This test holds the recording: open two screens and both are in the log, with
// a number. It does not hold the number's value - that is the phone's.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/diagnostics/frame_log.dart';
import 'package:astruct/state/app_state.dart';

import '../support/pump_app.dart' show pumpAppShell;

void main() {
  testWidgets('opening a screen records its first frame', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    resetFrameLog();

    final AppState s = AppState(
      webFonts: false,
      isAr: true,
      computeOffMain: true,
    )..openProject(referenceProject(name: 'reference'));
    await pumpAppShell(tester, s, navId: 'reports');
    await tester.pump(const Duration(milliseconds: 32));

    // The app's own way of moving: `navId` alone is a field, and the shell
    // hears about a move through `setNav`.
    s.setNav('checks');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));

    expect(firstFrameMs.keys, contains('reports'),
        reason: 'the reports page was never timed: ${firstFrameMs.keys}');
    expect(firstFrameMs.keys, contains('checks'),
        reason: 'the checks page was never timed: ${firstFrameMs.keys}');
    expect(firstFrameMs['reports'], greaterThanOrEqualTo(0));
    expect(firstFrameLines(), isNotEmpty);
    s.dispose();
  });
}
