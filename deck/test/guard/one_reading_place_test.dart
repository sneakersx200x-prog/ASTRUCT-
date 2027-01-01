// One reading, one place.
//
// `ProjectReading.read` is the whole design: every beam line, the column
// design and the footing chain. It is 4,487 ms on the reference project, and
// every call site that ran it inside a screen was a frame the reader saw as a
// hang - the assistant page, the footings page and the report button each had
// one. The app runs it once, off the UI thread, in `AppState`, and every page
// reads the answer from there.
//
// This guard holds that shape two ways, because either alone passes on broken
// code: a scan of `lib` for the call, and a count of the readings that actually
// ran on the main isolate while the design pages were opened.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/results/project_reading.dart' show readingRuns;
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart' show AppTheme;

void main() {
  test('lib reads the project in app_state.dart and nowhere else', () {
    final RegExp call = RegExp(r'ProjectReading\.read\(');
    final List<String> offenders = <String>[];
    int inAppState = 0;
    for (final FileSystemEntity f
        in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final List<String> lines = f.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        final String line = lines[i];
        if (!call.hasMatch(line)) continue;
        // A line that is only a comment is prose about the call, not the call.
        if (line.trimLeft().startsWith('//')) continue;
        if (f.path == 'lib/state/app_state.dart') {
          inAppState++;
        } else {
          offenders.add('${f.path}:${i + 1}: ${line.trim()}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'a reading outside app_state.dart is a design on the main '
          'isolate: ${offenders.join(' | ')}',
    );
    // The two the state owns: the synchronous path behind `computeOffMain`,
    // and the isolate the app actually uses.
    expect(inAppState, 2);
  });

  testWidgets('opening the design pages runs no reading on the main isolate',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // The app's own configuration: the reading runs off the UI thread.
    final AppState s = AppState(
      webFonts: false,
      isAr: true,
      computeOffMain: true,
    )
      ..openProject(referenceProject(name: 'reference'))
      ..navId = 'reports';
    await tester.pumpWidget(
      AppScope(
        state: s,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: MaterialApp(
            theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
            debugShowCheckedModeBanner: false,
            home: const AppShell(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    for (final String screen in <String>['reports', 'footings', 'assistant']) {
      s.navId = screen;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(
      readingRuns,
      0,
      reason: 'a screen solved the design itself: readingRuns=$readingRuns',
    );
    s.dispose();
  });
}
