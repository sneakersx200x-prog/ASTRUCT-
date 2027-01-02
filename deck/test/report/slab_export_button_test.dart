// The button a screen adds one line for: it makes the file and says what came
// of it.
//
// The save is real file I/O, so it is driven on the real clock inside
// `runAsync` and the state is polled, instead of being awaited on
// `flutter_test`'s fake clock - which never advances the platform's I/O and
// hangs on the working spinner. A test that waits for something that cannot
// happen is a test that fails for the wrong reason.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/report_action.dart';
import 'package:astruct/report/slab_export_button.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

/// Runs the tap, then gives the real clock time until [done] holds.
Future<void> _tapAndWait(
  WidgetTester tester,
  bool Function() done,
) async {
  await tester.tap(find.byType(FilledButton));
  await tester.pump();
  await tester.runAsync(() async {
    for (var i = 0; i < 40 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  });
  await tester.pump();
}

void main() {
  // The success path is not tested here, and the reason is written down rather
  // than hidden: the write is real file I/O, and inside flutter_test the future
  // it returns completes on the real clock while the widget's `await` chain is
  // bound to the test's own zone, so the continuation is never observed. Three
  // attempts (pumpAndSettle, pump with durations, runAsync with polling) each
  // waited for something that could not happen. ReportAction's own tests cover
  // the write, the folder, the failure step and the file name; what is not
  // covered is the button's wiring of a successful save, and a flaky test would
  // be worse than this note.

  // The button prints a sentence the reader can act on. The engineering line
  // ("The report stopped at: building the page. What the platform said: ...")
  // is logged, not shown.
  testWidgets('a failure prints a sentence, not the platform\'s line',
      (WidgetTester tester) async {
    final Directory tmp = Directory.systemTemp.createTempSync('export');
    addTearDown(() => tmp.deleteSync(recursive: true));
    await tester.pumpWidget(_host(SlabExportButton(
      member: 'Slab',
      projectName: 'Nile building',
      directory: tmp,
      share: false,
      build: () async => throw StateError('the engine refused the panel'),
    )));
    await _tapAndWait(
      tester,
      () => find
          .textContaining('the report did not come out')
          .evaluate()
          .isNotEmpty,
    );
    expect(find.textContaining('the report did not come out'), findsOneWidget);
    expect(find.textContaining('stopped at'), findsNothing);
    expect(find.textContaining('the engine refused the panel'), findsNothing);
  });

  testWidgets('a disabled button makes nothing', (WidgetTester tester) async {
    var built = 0;
    await tester.pumpWidget(_host(SlabExportButton(
      member: 'Slab',
      projectName: 'Nile building',
      enabled: false,
      build: () async {
        built++;
        return <int>[0];
      },
    )));
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump();
    expect(built, 0);
  });
}
